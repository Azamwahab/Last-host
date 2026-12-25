--!strict
--[[
	Physical body identity, body-specific state and exclusive controller ownership.
	Pure logic: no Roblox APIs and no yields, so every mutation is atomic.

	Each controller change raises the body's generation. AI leases and pending transfers
	remember the generation they saw, so anything older is stale.
]]

export type Controller =
	{ kind: "Player", consciousnessId: string }
	| { kind: "AI" }
	| { kind: "Unavailable", reason: string }

export type Reload = { weapon: string, endsAt: number, generation: number }

export type BodyState = {
	health: number,
	maxHealth: number,
	infection: number,
	equipment: { string },
	equipped: string?,
	ammo: { [string]: number }, -- rounds in each weapon's magazine
	reserve: { [string]: number },
	reload: Reload?,
	nextFireAt: number, -- cadence belongs to the body, so switching cannot bypass it
	version: number, -- raised on every change a client should see
}

export type StateSpec = {
	health: number,
	maxHealth: number,
	infection: number,
	ammo: { [string]: number },
	equipment: { string },
	equipped: string?,
	reserve: { [string]: number }?,
}

export type Body = {
	id: string,
	sessionId: string,
	classId: string,
	handle: any, -- the physical rig; opaque here
	state: BodyState,
	controller: Controller,
	generation: number,
}

export type BodySpec = {
	classId: string,
	handle: any,
	state: StateSpec,
	unavailableReason: string?,
}

local HostRegistry = {}
HostRegistry.__index = HostRegistry

type Fields = {
	sessionId: string,
	_nextId: number,
	_bodies: { [string]: Body },
	_byHandle: { [any]: string },
	_byConsciousness: { [string]: string },
}
export type HostRegistry = typeof(setmetatable({} :: Fields, HostRegistry))

-- Allowed controller transitions. Player -> Player is deliberately absent.
local TRANSITIONS: { [string]: { [string]: boolean } } = {
	AI = { Player = true, Unavailable = true },
	Player = { AI = true, Unavailable = true },
	Unavailable = { AI = true },
}

-- Only a temporarily disabled body may return to play.
local RECOVERABLE_REASON = "Disabled"

local function isNumberIn(value: any, low: number, high: number): boolean
	return type(value) == "number" and value >= low and value <= high
end

local function areCounts(counts: any): boolean
	if type(counts) ~= "table" then
		return false
	end
	for _, count in counts do
		if not isNumberIn(count, 0, 1e6) or count % 1 ~= 0 then
			return false
		end
	end
	return true
end

local function isValidState(state: any): boolean
	if type(state) ~= "table" or not areCounts(state.ammo) or type(state.equipment) ~= "table" then
		return false
	end
	if state.reserve ~= nil and not areCounts(state.reserve) then
		return false
	end
	if state.equipped ~= nil and not table.find(state.equipment, state.equipped) then
		return false
	end
	return isNumberIn(state.maxHealth, 1, 1e6)
		and isNumberIn(state.health, 0, state.maxHealth)
		and state.health > 0
		and isNumberIn(state.infection, 0, 100)
end

function HostRegistry.new(sessionId: string): HostRegistry
	return setmetatable(
		{
			sessionId = sessionId,
			_nextId = 1,
			_bodies = {},
			_byHandle = {},
			_byConsciousness = {},
		} :: Fields,
		HostRegistry
	)
end

local function changeController(self: HostRegistry, body: Body, controller: Controller): boolean
	if not TRANSITIONS[body.controller.kind][controller.kind] then
		return false
	end
	if body.controller.kind == "Player" then
		self._byConsciousness[body.controller.consciousnessId] = nil
	end
	if controller.kind == "Player" then
		self._byConsciousness[controller.consciousnessId] = body.id
	end
	body.controller = controller
	body.generation += 1
	return true
end

-- Registers an existing rig. Returns nil and a reason if it cannot be registered.
function HostRegistry.register(self: HostRegistry, spec: BodySpec): (Body?, string?)
	if spec.handle == nil then
		return nil, "missing rig"
	elseif self._byHandle[spec.handle] then
		return nil, "rig already registered"
	elseif not isValidState(spec.state) then
		return nil, "invalid body state"
	end

	local body: Body = {
		id = `{self.sessionId}:B{self._nextId}`,
		sessionId = self.sessionId,
		classId = spec.classId,
		handle = spec.handle,
		state = {
			health = spec.state.health,
			maxHealth = spec.state.maxHealth,
			infection = spec.state.infection,
			ammo = table.clone(spec.state.ammo),
			equipment = table.clone(spec.state.equipment),
			equipped = spec.state.equipped or spec.state.equipment[1],
			reserve = table.clone(spec.state.reserve or {}),
			reload = nil,
			nextFireAt = 0,
			version = 1,
		},
		controller = if spec.unavailableReason
			then { kind = "Unavailable", reason = spec.unavailableReason }
			else { kind = "AI" },
		generation = 1,
	}
	self._nextId += 1
	self._bodies[body.id] = body
	self._byHandle[body.handle] = body.id
	return body, nil
end

function HostRegistry.get(self: HostRegistry, bodyId: string): Body?
	return self._bodies[bodyId]
end

function HostRegistry.all(self: HostRegistry): { Body }
	local bodies: { Body } = {}
	for _, body in self._bodies do
		table.insert(bodies, body)
	end
	table.sort(bodies, function(a: Body, b: Body)
		return a.id < b.id
	end)
	return bodies
end

function HostRegistry.bodyOf(self: HostRegistry, consciousnessId: string): Body?
	local bodyId = self._byConsciousness[consciousnessId]
	return if bodyId then self._bodies[bodyId] else nil
end

-- AI -> Player. Fails if either side already has a partner.
function HostRegistry.assignPlayer(self: HostRegistry, bodyId: string, consciousnessId: string): boolean
	local body = self._bodies[bodyId]
	if not body or body.state.health <= 0 or self._byConsciousness[consciousnessId] then
		return false
	end
	return changeController(self, body, { kind = "Player", consciousnessId = consciousnessId })
end

-- Player -> AI.
function HostRegistry.releasePlayer(self: HostRegistry, bodyId: string): boolean
	local body = self._bodies[bodyId]
	if not body or body.controller.kind ~= "Player" then
		return false
	end
	return changeController(self, body, { kind = "AI" })
end

-- Moves one consciousness between two existing bodies, or changes nothing.
function HostRegistry.transfer(
	self: HostRegistry,
	consciousnessId: string,
	sourceId: string,
	targetId: string
): boolean
	local source, target = self._bodies[sourceId], self._bodies[targetId]
	if
		not source
		or not target
		or source == target
		or self._byConsciousness[consciousnessId] ~= sourceId
		or target.controller.kind ~= "AI"
		or target.state.health <= 0
	then
		return false
	end
	changeController(self, source, { kind = "AI" })
	changeController(self, target, { kind = "Player", consciousnessId = consciousnessId })
	return true
end

function HostRegistry.markUnavailable(self: HostRegistry, bodyId: string, reason: string): boolean
	local body = self._bodies[bodyId]
	return body ~= nil and changeController(self, body, { kind = "Unavailable", reason = reason })
end

function HostRegistry.markAvailable(self: HostRegistry, bodyId: string): boolean
	local body = self._bodies[bodyId]
	if
		not body
		or body.controller.kind ~= "Unavailable"
		or body.controller.reason ~= RECOVERABLE_REASON
		or body.state.health <= 0
	then
		return false
	end
	return changeController(self, body, { kind = "AI" })
end

function HostRegistry.setHealth(self: HostRegistry, bodyId: string, health: number)
	local body = self._bodies[bodyId]
	if body and health == health then
		body.state.health = math.clamp(health, 0, body.state.maxHealth)
		body.state.version += 1
	end
end

-- Forgets a body whose rig no longer exists. IDs are never reused.
function HostRegistry.remove(self: HostRegistry, bodyId: string)
	local body = self._bodies[bodyId]
	if body then
		changeController(self, body, { kind = "Unavailable", reason = "Removed" })
		self._bodies[bodyId] = nil
		self._byHandle[body.handle] = nil
	end
end

return HostRegistry
