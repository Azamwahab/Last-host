--!strict
--[[
	Server-authoritative combat for one session. Pure logic: rays, positions and rigs are
	reached through the injected Engine, and nothing here yields.

	Players act through request(); AI acts through the *AsAI functions with a current
	AIHandoff lease. Both share the same weapon, ammunition and damage code.
]]

local AIHandoff = require("./AIHandoff")
local DamageRules = require("./DamageRules")
local HostRegistry = require("./HostRegistry")
local Vitals = require("./Vitals")

type Body = HostRegistry.Body

export type Vec = { x: number, y: number, z: number }

export type Hit = { position: Vec, distance: number, bodyId: string? }

export type Engine = {
	-- Where the server sees this body's shots start, or nil if the rig is unusable.
	shotOrigin: (body: Body) -> Vec?,
	-- First thing hit, ignoring the shooter and dead bodies.
	raycast: (shooter: Body, origin: Vec, direction: Vec, range: number) -> Hit?,
	distance: (source: Body, target: Body) -> number?,
	hasLineOfSight: (source: Body, target: Body) -> boolean,
	-- Nothing solid between the two torsos, so a low wall stops a melee attack.
	hasReach: (source: Body, target: Body) -> boolean,
	showWeapon: (body: Body) -> (),
}

export type Weapon = {
	magazine: number,
	reserve: number,
	damage: number,
	pellets: number,
	spreadDegrees: number,
	fireInterval: number,
	automatic: boolean,
	reloadTime: number,
	range: number,
	recoil: number,
}

export type Settings = {
	playerHumanToInfected: number,
	infectedToPlayerHuman: number,
	aiHumanToInfected: number,
	infectedToAiHuman: number,
	requestBurst: number,
	requestsPerSecond: number,
	cadenceTolerance: number,
	switchTime: number,
	maxAimDistance: number,
}

export type Class = {
	faction: string,
	attack: { damage: number, interval: number, range: number }?,
}

export type Control = { sessionId: string, phase: string, transferPending: boolean }

export type DamageReport = {
	attackerId: string,
	targetId: string,
	base: number,
	multiplier: number,
	applied: number,
	health: number,
	killed: boolean,
}

export type Dependencies = {
	registry: HostRegistry.HostRegistry,
	handoff: AIHandoff.AIHandoff,
	vitals: Vitals.Vitals,
	engine: Engine,
	settings: Settings,
	weapons: { [string]: Weapon },
	classOf: (classId: string) -> Class?,
	control: (consciousnessId: string) -> Control?,
	now: () -> number,
	random: () -> number,
	emit: (consciousnessId: string, event: { [string]: any }) -> (),
	onDamage: ((DamageReport) -> ())?,
	-- Every accepted shot, player or AI, for hearing and presentation.
	onShot: ((body: Body, weaponId: string, shots: { { from: Vec, to: Vec, hit: boolean } }) -> ())?,
	log: (string) -> (),
}

export type Result = {
	ok: boolean,
	code: string?,
	shots: { { from: Vec, to: Vec, hit: boolean } }?,
	hits: { { bodyId: string, damage: number, killed: boolean } }?,
}

type Channel = {
	lastRequestId: number,
	tokens: number,
	updatedAt: number,
	sentBodyId: string?,
	sentVersion: number,
}

local CombatService = {}
CombatService.__index = CombatService

type Fields = {
	_deps: Dependencies,
	_channels: { [string]: Channel },
}
export type CombatService = typeof(setmetatable({} :: Fields, CombatService))

local MAX_REQUEST_ID = 2 ^ 53
local MIN_AIM_DISTANCE = 0.5
local ACTIONS = { Fire = true, Reload = true, Equip = true }

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 128
end

local function isCount(value: any): boolean
	return type(value) == "number" and value >= 1 and value < MAX_REQUEST_ID and value % 1 == 0
end

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e7
end

local function isVec(value: any): boolean
	return type(value) == "table" and isFinite(value.x) and isFinite(value.y) and isFinite(value.z)
end

local function add(a: Vec, b: Vec, scale: number): Vec
	return { x = a.x + b.x * scale, y = a.y + b.y * scale, z = a.z + b.z * scale }
end

local function length(v: Vec): number
	return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
end

local function unit(v: Vec): Vec
	local size = length(v)
	return { x = v.x / size, y = v.y / size, z = v.z / size }
end

local function cross(a: Vec, b: Vec): Vec
	return { x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x }
end

-- A random direction inside a cone around `direction`.
local function scatter(direction: Vec, degrees: number, random: () -> number): Vec
	local reference = if math.abs(direction.y) < 0.99 then { x = 0, y = 1, z = 0 } else { x = 1, y = 0, z = 0 }
	local right = unit(cross(direction, reference))
	local up = cross(right, direction)
	local angle = math.rad(degrees) * math.sqrt(random())
	local turn = random() * 2 * math.pi
	local side = add(add({ x = 0, y = 0, z = 0 }, right, math.cos(turn)), up, math.sin(turn))
	return unit(add(add({ x = 0, y = 0, z = 0 }, direction, math.cos(angle)), side, math.sin(angle)))
end

function CombatService.new(deps: Dependencies): CombatService
	return setmetatable({ _deps = deps, _channels = {} } :: Fields, CombatService)
end

local function channelFor(self: CombatService, consciousnessId: string): Channel
	local existing = self._channels[consciousnessId]
	if existing then
		return existing
	end
	local channel: Channel = {
		lastRequestId = 0,
		tokens = self._deps.settings.requestBurst,
		updatedAt = self._deps.now(),
		sentBodyId = nil,
		sentVersion = 0,
	}
	self._channels[consciousnessId] = channel
	return channel
end

function CombatService.forget(self: CombatService, consciousnessId: string)
	self._channels[consciousnessId] = nil
end

local function stateOf(self: CombatService, body: Body): { [string]: any }
	local state = body.state
	local reload = state.reload
	return {
		bodyId = body.id,
		generation = body.generation,
		version = state.version,
		health = state.health,
		maxHealth = state.maxHealth,
		equipment = table.clone(state.equipment),
		equipped = state.equipped,
		ammo = table.clone(state.ammo),
		reserve = table.clone(state.reserve),
		reloadRemaining = if reload and reload.generation == body.generation
			then math.max(0, reload.endsAt - self._deps.now())
			else nil,
	}
end

local function send(self: CombatService, consciousnessId: string, event: { [string]: any })
	event.sessionId = self._deps.registry.sessionId
	local body = self._deps.registry:bodyOf(consciousnessId)
	if body then
		event.state = stateOf(self, body)
		local channel = channelFor(self, consciousnessId)
		channel.sentBodyId, channel.sentVersion = body.id, body.state.version
	end
	local ok, err = pcall(self._deps.emit, consciousnessId, event)
	if not ok then
		self._deps.log(`combat event delivery failed for {consciousnessId}: {err}`)
	end
end

-- Finishes a due reload, or drops one that no longer applies.
local function settle(self: CombatService, body: Body)
	local state = body.state
	local reload = state.reload
	if not reload then
		return
	end
	if reload.generation ~= body.generation or state.health <= 0 then
		state.reload = nil -- control changed or the body died: nothing is loaded
		state.version += 1
		return
	end
	local weapon = self._deps.weapons[reload.weapon]
	if self._deps.now() < reload.endsAt or not weapon then
		return
	end
	local loaded = state.ammo[reload.weapon] or 0
	local moved = math.min(weapon.magazine - loaded, state.reserve[reload.weapon] or 0)
	state.ammo[reload.weapon] = loaded + moved
	state.reserve[reload.weapon] = (state.reserve[reload.weapon] or 0) - moved
	state.reload = nil
	state.version += 1
end

local function applyDamage(self: CombatService, attacker: Body, target: Body, base: number): (number, boolean)
	local deps = self._deps
	local from, to = deps.classOf(attacker.classId), deps.classOf(target.classId)
	if not from or not to then
		return 0, false
	end
	-- Read before damage: death changes the target's controller.
	local multiplier = DamageRules.multiplier(deps.settings, attacker, from.faction, target, to.faction)
	local applied, killed = deps.vitals:damage(target.id, base * multiplier)
	if applied > 0 and deps.onDamage then
		deps.onDamage({
			attackerId = attacker.id,
			targetId = target.id,
			base = base,
			multiplier = multiplier,
			applied = applied,
			health = target.state.health,
			killed = killed,
		})
	end
	return applied, killed
end

local function fire(self: CombatService, body: Body, weaponId: string, aim: Vec): Result
	local deps, state = self._deps, body.state
	local weapon = deps.weapons[weaponId]
	if not weapon or state.equipped ~= weaponId or not table.find(state.equipment, weaponId) then
		return { ok = false, code = "WrongWeapon" }
	elseif state.reload then
		return { ok = false, code = "Reloading" }
	end
	local now = deps.now()
	if now < state.nextFireAt - deps.settings.cadenceTolerance then
		return { ok = false, code = "TooFast" }
	elseif (state.ammo[weaponId] or 0) <= 0 then
		return { ok = false, code = "Empty" }
	end
	local origin = deps.engine.shotOrigin(body)
	if not origin or not isVec(origin) then
		return { ok = false, code = "Unavailable" }
	end
	local toAim = add(aim, origin, -1)
	local distance = length(toAim)
	if distance < MIN_AIM_DISTANCE or distance > deps.settings.maxAimDistance then
		return { ok = false, code = "InvalidAim" }
	end

	state.ammo[weaponId] -= 1
	-- Scheduling from the previous shot keeps the average rate at or below the limit.
	state.nextFireAt = math.max(state.nextFireAt, now) + weapon.fireInterval
	state.version += 1

	local direction = unit(toAim)
	local shots = {}
	local damage: { [string]: number } = {}
	local order: { string } = {}
	for _ = 1, weapon.pellets do
		local pellet = scatter(direction, weapon.spreadDegrees, deps.random)
		local hit = deps.engine.raycast(body, origin, pellet, weapon.range)
		-- Engine results are checked before they can hurt anyone.
		if
			hit
			and not (isVec(hit.position) and hit.distance >= 0 and hit.distance <= weapon.range + 1)
		then
			hit = nil
		end
		local target = if hit and hit.bodyId then deps.registry:get(hit.bodyId) else nil
		local struck = target ~= nil
			and target ~= body
			and target.sessionId == body.sessionId
			and target.state.health > 0
		if struck and target then
			if not damage[target.id] then
				table.insert(order, target.id)
			end
			damage[target.id] = (damage[target.id] or 0) + weapon.damage
		end
		table.insert(shots, {
			from = origin,
			to = if hit then hit.position else add(origin, pellet, weapon.range),
			hit = hit ~= nil,
		})
	end

	if deps.onShot then
		deps.onShot(body, weaponId, shots)
	end
	local hits = {}
	for _, targetId in order do
		local target = deps.registry:get(targetId)
		if target then
			local applied, killed = applyDamage(self, body, target, damage[targetId])
			if applied > 0 then
				table.insert(hits, { bodyId = targetId, damage = applied, killed = killed })
			end
		end
	end
	return { ok = true, shots = shots, hits = hits }
end

local function reload(self: CombatService, body: Body, weaponId: string): Result
	local deps, state = self._deps, body.state
	local weapon = deps.weapons[weaponId]
	if not weapon or state.equipped ~= weaponId then
		return { ok = false, code = "WrongWeapon" }
	elseif state.reload then
		return { ok = false, code = "Reloading" }
	elseif (state.ammo[weaponId] or 0) >= weapon.magazine then
		return { ok = false, code = "MagazineFull" }
	elseif (state.reserve[weaponId] or 0) <= 0 then
		return { ok = false, code = "NoReserve" }
	end
	state.reload = { weapon = weaponId, endsAt = deps.now() + weapon.reloadTime, generation = body.generation }
	state.version += 1
	return { ok = true }
end

local function equip(self: CombatService, body: Body, weaponId: string): Result
	local deps, state = self._deps, body.state
	if not deps.weapons[weaponId] or not table.find(state.equipment, weaponId) then
		return { ok = false, code = "NoWeapon" }
	elseif state.equipped == weaponId then
		return { ok = false, code = "AlreadyEquipped" }
	end
	state.equipped = weaponId
	state.reload = nil -- switching interrupts a reload
	state.nextFireAt = math.max(state.nextFireAt, deps.now() + deps.settings.switchTime)
	state.version += 1
	local ok, err = pcall(deps.engine.showWeapon, body)
	if not ok then
		deps.log(`weapon display failed for {body.id}: {err}`)
	end
	return { ok = true }
end

local function act(self: CombatService, body: Body, action: string, weaponId: string, aim: any): Result
	settle(self, body)
	if body.state.health <= 0 then
		return { ok = false, code = "Dead" }
	end
	if action == "Fire" then
		if not isVec(aim) then
			return { ok = false, code = "InvalidAim" }
		end
		return fire(self, body, weaponId, aim)
	elseif action == "Reload" then
		return reload(self, body, weaponId)
	end
	return equip(self, body, weaponId)
end

-- Handles one player request. The sender, not the payload, decides who is acting.
function CombatService.request(self: CombatService, consciousnessId: string, payload: any): Result
	local deps = self._deps
	local control = deps.control(consciousnessId)
	if not control then
		return { ok = false, code = "SessionClosed" }
	end
	local channel = channelFor(self, consciousnessId)
	local now, settings = deps.now(), deps.settings
	local tokens = math.min(
		settings.requestBurst,
		channel.tokens + math.max(0, now - channel.updatedAt) * settings.requestsPerSecond
	)
	if tokens < 1 then
		return { ok = false, code = "RateLimited" } -- no reply, so spam is not amplified
	end
	channel.tokens, channel.updatedAt = tokens - 1, now

	local requestId: number? = nil
	local function reject(code: string): Result
		send(self, consciousnessId, {
			type = "Rejected",
			code = code,
			requestId = requestId,
			lastRequestId = channel.lastRequestId,
		})
		return { ok = false, code = code }
	end

	if
		type(payload) ~= "table"
		or not isCount(payload.requestId)
		or not isId(payload.sessionId)
		or not isId(payload.bodyId)
		or not isCount(payload.generation)
		or not ACTIONS[payload.action]
		or not isId(payload.weapon)
		or (payload.action == "Fire" and not isVec(payload.aim))
	then
		return reject("InvalidRequest")
	end
	requestId = payload.requestId
	if payload.requestId <= channel.lastRequestId then
		return reject("StaleRequest")
	end
	channel.lastRequestId = payload.requestId

	if payload.sessionId ~= control.sessionId then
		return reject("SessionMismatch")
	elseif control.phase ~= "Active" then
		return reject("NotEmbodied")
	elseif control.transferPending then
		return reject("Transferring")
	end
	local body = deps.registry:bodyOf(consciousnessId)
	if not body or body.id ~= payload.bodyId then
		return reject("SourceMismatch")
	elseif body.generation ~= payload.generation then
		return reject("StaleController")
	end

	local result = act(self, body, payload.action, payload.weapon, payload.aim)
	if not result.ok then
		return reject(result.code :: string)
	end
	send(self, consciousnessId, {
		type = if payload.action == "Fire" then "Fired" else "State",
		requestId = requestId,
		shots = result.shots,
		hits = result.hits,
	})
	return result
end

-- AI interfaces -----------------------------------------------------------------------
-- A lease dies when the body changes controller, so delayed AI callbacks do nothing.

local function leased(self: CombatService, lease: AIHandoff.Lease): Body?
	if not self._deps.handoff:isCurrent(lease) then
		return nil
	end
	return self._deps.registry:get(lease.bodyId)
end

local function actAsAI(self: CombatService, lease: AIHandoff.Lease, action: string, aim: Vec?): Result
	local body = leased(self, lease)
	if not body then
		return { ok = false, code = "StaleController" }
	end
	local weapon = body.state.equipped
	if not weapon then
		return { ok = false, code = "NoWeapon" }
	end
	return act(self, body, action, weapon, aim)
end

function CombatService.fireAsAI(self: CombatService, lease: AIHandoff.Lease, aim: Vec): Result
	return actAsAI(self, lease, "Fire", aim)
end

function CombatService.reloadAsAI(self: CombatService, lease: AIHandoff.Lease): Result
	return actAsAI(self, lease, "Reload", nil)
end

function CombatService.equipAsAI(self: CombatService, lease: AIHandoff.Lease, weaponId: string): Result
	local body = leased(self, lease)
	if not body then
		return { ok = false, code = "StaleController" }
	end
	return act(self, body, "Equip", weaponId, nil)
end

function CombatService.meleeAsAI(self: CombatService, lease: AIHandoff.Lease, targetId: string): Result
	local deps = self._deps
	local body = leased(self, lease)
	if not body then
		return { ok = false, code = "StaleController" }
	end
	local class = deps.classOf(body.classId)
	local attack = class and class.attack
	local target = deps.registry:get(targetId)
	local targetClass = target and deps.classOf(target.classId)
	if not attack then
		return { ok = false, code = "NoWeapon" }
	elseif body.state.health <= 0 then
		return { ok = false, code = "Dead" }
	elseif
		not class
		or not target
		or not targetClass
		or target.state.health <= 0
		or targetClass.faction == class.faction
	then
		return { ok = false, code = "InvalidTarget" }
	elseif deps.now() < body.state.nextFireAt then
		return { ok = false, code = "TooFast" }
	end
	local distance = deps.engine.distance(body, target)
	if not distance or not (distance <= attack.range) then
		return { ok = false, code = "OutOfRange" }
	elseif not deps.engine.hasLineOfSight(body, target) or not deps.engine.hasReach(body, target) then
		return { ok = false, code = "Obstructed" }
	end
	body.state.nextFireAt = deps.now() + attack.interval
	local applied, killed = applyDamage(self, body, target, attack.damage)
	return { ok = true, hits = { { bodyId = targetId, damage = applied, killed = killed } } }
end

-- Call every settings.updateInterval: completes reloads and sends each player at most one
-- state update per call for changes made by others (damage, reload completion).
function CombatService.update(self: CombatService)
	local registry = self._deps.registry
	for _, body in registry:all() do
		settle(self, body)
		local controller = body.controller
		if controller.kind == "Player" then
			local channel = channelFor(self, controller.consciousnessId)
			if channel.sentBodyId ~= body.id or channel.sentVersion ~= body.state.version then
				send(self, controller.consciousnessId, { type = "State" })
			end
		end
	end
end

return CombatService
