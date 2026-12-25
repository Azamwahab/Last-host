--!strict
--[[
	Client view of combat for the controlled body. Pure logic: it paces input, predicts the
	magazine by the shots not yet answered and takes everything else from the server.
]]

export type Vec = { x: number, y: number, z: number }

export type Weapon = {
	magazine: number,
	fireInterval: number,
	automatic: boolean,
	reloadTime: number,
	spreadDegrees: number,
	recoil: number,
}

export type Settings = { switchTime: number, unansweredTimeout: number }

export type View = {
	bodyId: string,
	generation: number,
	version: number,
	health: number,
	maxHealth: number,
	equipment: { string },
	equipped: string?,
	ammo: { [string]: number },
	reserve: { [string]: number },
	reloadEndsAt: number?,
}

export type Notification =
	{ kind: "shot", weapon: string }
	| { kind: "result", shots: { any }, hits: { any } }
	| { kind: "resync" }

export type Display = {
	health: number,
	maxHealth: number,
	weapon: string?,
	magazine: number,
	reserve: number,
	reloadRemaining: number?,
	reloadFraction: number,
	canSwitch: boolean,
	notice: string?,
	marker: ("hit" | "kill")?,
	hurt: boolean,
	spreadDegrees: number,
}

export type Dependencies = {
	settings: Settings,
	weapons: { [string]: Weapon },
	now: () -> number,
	send: (payload: { [string]: any }) -> (),
	notify: (notification: Notification) -> (),
}

export type State = {
	sessionId: string?,
	body: View?,
	trigger: boolean,
	suppressed: boolean,
}

local NOTICE_SECONDS = 2
local MARKER_SECONDS = 0.25
local HURT_SECONDS = 0.5

local RESYNC = { StaleController = true, SourceMismatch = true, NotEmbodied = true, SessionMismatch = true }
local SHOWN = { Empty = true, NoReserve = true, Dead = true, Unavailable = true, InvalidAim = true }

local CombatClient = {}
CombatClient.__index = CombatClient

type Sent = { action: string, weapon: string, sentAt: number }
type Fields = {
	state: State,
	_deps: Dependencies,
	_nextRequestId: number,
	_unanswered: { [number]: Sent },
	_nextShotAt: number,
	_notice: { code: string, expiresAt: number }?,
	_marker: { killed: boolean, expiresAt: number }?,
	_hurtUntil: number,
}
export type CombatClient = typeof(setmetatable({} :: Fields, CombatClient))

function CombatClient.new(deps: Dependencies): CombatClient
	return setmetatable(
		{
			state = { sessionId = nil, body = nil, trigger = false, suppressed = false } :: State,
			_deps = deps,
			_nextRequestId = 1,
			_unanswered = {},
			_nextShotAt = 0,
			_notice = nil,
			_marker = nil,
			_hurtUntil = 0,
		} :: Fields,
		CombatClient
	)
end

local function reset(self: CombatClient)
	self.state.trigger = false
	table.clear(self._unanswered)
	self._nextShotAt = 0
	self._notice = nil
	self._marker = nil
	self._hurtUntil = 0
end

local function setNotice(self: CombatClient, code: string)
	self._notice = { code = code, expiresAt = self._deps.now() + NOTICE_SECONDS }
end

local function apply(self: CombatClient, body: View, data: any)
	if data.health < body.health then
		self._hurtUntil = self._deps.now() + HURT_SECONDS
	end
	body.version = data.version
	body.health = data.health
	body.maxHealth = data.maxHealth
	body.equipment = data.equipment
	body.equipped = data.equipped
	body.ammo = data.ammo
	body.reserve = data.reserve
	body.reloadEndsAt = if data.reloadRemaining then self._deps.now() + data.reloadRemaining else nil
end

-- Follows the body the possession controller reports. Its summaries also seed the state.
function CombatClient.sync(self: CombatClient, sessionId: string?, summary: any?)
	local state = self.state
	if not sessionId or not summary then
		if state.body then
			state.body = nil
			reset(self)
		end
		return
	end
	if state.sessionId ~= sessionId then
		state.sessionId = sessionId
		state.body = nil
		self._nextRequestId = 1
	end
	local body = state.body
	if not body or body.bodyId ~= summary.bodyId or body.generation ~= summary.generation then
		reset(self)
		local fresh: View = {
			bodyId = summary.bodyId,
			generation = summary.generation,
			version = 0,
			health = summary.health,
			maxHealth = summary.maxHealth,
			equipment = {},
			equipped = nil,
			ammo = {},
			reserve = {},
			reloadEndsAt = nil,
		}
		apply(self, fresh, summary)
		state.body = fresh
	elseif summary.version > body.version then
		apply(self, body, summary)
	end
end

local function pending(self: CombatClient, action: string, weapon: string?): number
	local count = 0
	for _, sent in self._unanswered do
		if sent.action == action and (not weapon or sent.weapon == weapon) then
			count += 1
		end
	end
	return count
end

function CombatClient.magazine(self: CombatClient): number
	local body = self.state.body
	local weapon = body and body.equipped
	if not body or not weapon then
		return 0
	end
	return math.max(0, (body.ammo[weapon] or 0) - pending(self, "Fire", weapon))
end

function CombatClient.isReloading(self: CombatClient): boolean
	local body = self.state.body
	return body ~= nil and (body.reloadEndsAt ~= nil or pending(self, "Reload") > 0)
end

local function ready(self: CombatClient): (View?, string?)
	local body = self.state.body
	if not body or self.state.suppressed or body.health <= 0 or not body.equipped then
		return nil, nil
	end
	return body, body.equipped
end

local function send(self: CombatClient, body: View, action: string, weapon: string, aim: Vec?)
	local requestId = self._nextRequestId
	self._nextRequestId += 1
	self._unanswered[requestId] = { action = action, weapon = weapon, sentAt = self._deps.now() }
	self._deps.send({
		requestId = requestId,
		sessionId = self.state.sessionId,
		bodyId = body.bodyId,
		generation = body.generation,
		action = action,
		weapon = weapon,
		aim = aim,
	})
end

-- While suppressed (targeting, transferring, no body) no combat input does anything.
function CombatClient.setSuppressed(self: CombatClient, suppressed: boolean)
	self.state.suppressed = suppressed
	if suppressed then
		self.state.trigger = false
	end
end

function CombatClient.triggerDown(self: CombatClient)
	if ready(self) then
		self.state.trigger = true
	end
end

function CombatClient.triggerUp(self: CombatClient)
	self.state.trigger = false
end

function CombatClient.reload(self: CombatClient)
	local body, weaponId = ready(self)
	if not body or not weaponId then
		return
	end
	local weapon = self._deps.weapons[weaponId]
	if not weapon or self:isReloading() or self:magazine() >= weapon.magazine then
		return
	end
	if (body.reserve[weaponId] or 0) <= 0 then
		setNotice(self, "NoReserve")
		return
	end
	send(self, body, "Reload", weaponId, nil)
end

function CombatClient.switchWeapon(self: CombatClient)
	local body, equipped = ready(self)
	if not body or not equipped or #body.equipment < 2 or pending(self, "Equip") > 0 then
		return
	end
	local index = table.find(body.equipment, equipped) or 0
	self.state.trigger = false
	self._nextShotAt = math.max(self._nextShotAt, self._deps.now() + self._deps.settings.switchTime)
	send(self, body, "Equip", body.equipment[index % #body.equipment + 1], nil)
end

function CombatClient.handle(self: CombatClient, event: any)
	if type(event) ~= "table" or event.sessionId ~= self.state.sessionId then
		return
	end
	if event.requestId then
		self._unanswered[event.requestId] = nil
	end
	local body = self.state.body
	local data = event.state
	local current = body ~= nil
		and data ~= nil
		and data.bodyId == body.bodyId
		and data.generation == body.generation
	if current and body and data.version >= body.version then
		apply(self, body, data)
	end

	if event.type == "Fired" and current then
		local hits = event.hits or {}
		if #hits > 0 then
			local killed = false
			for _, hit in hits do
				killed = killed or hit.killed
			end
			self._marker =
				{ killed = killed, expiresAt = self._deps.now() + MARKER_SECONDS * (if killed then 2 else 1) }
		end
		self._deps.notify({ kind = "result", shots = event.shots or {}, hits = hits })
	elseif event.type == "Rejected" then
		if event.code == "StaleRequest" and event.lastRequestId then
			self._nextRequestId = math.max(self._nextRequestId, event.lastRequestId + 1)
		elseif RESYNC[event.code] then
			self.state.trigger = false
			self._deps.notify({ kind = "resync" })
		elseif SHOWN[event.code] then
			setNotice(self, event.code)
		end
	end
end

-- Call every frame. aim returns the world point under the crosshair.
function CombatClient.update(self: CombatClient, aim: () -> Vec?)
	local deps, now = self._deps, self._deps.now()
	for requestId, sent in self._unanswered do
		if now - sent.sentAt > deps.settings.unansweredTimeout then
			self._unanswered[requestId] = nil -- lost or rate limited
		end
	end
	local body, weaponId = ready(self)
	if not self.state.trigger or not body or not weaponId then
		return
	end
	local weapon = deps.weapons[weaponId]
	if not weapon or self:isReloading() then
		if weapon and not weapon.automatic then
			self.state.trigger = false
		end
		return
	end
	if self:magazine() <= 0 then
		if (body.reserve[weaponId] or 0) > 0 then
			self:reload()
		else
			setNotice(self, "NoReserve")
		end
		self.state.trigger = false
		return
	end
	if now < self._nextShotAt then
		return
	end
	local point = aim()
	if not point then
		return
	end
	send(self, body, "Fire", weaponId, point)
	self._nextShotAt = math.max(now, self._nextShotAt) + weapon.fireInterval
	if not weapon.automatic then
		self.state.trigger = false
	end
	deps.notify({ kind = "shot", weapon = weaponId })
end

-- Nil while no body is controlled.
function CombatClient.display(self: CombatClient): Display?
	local body = self.state.body
	if not body then
		return nil
	end
	local now = self._deps.now()
	local weaponId = body.equipped
	local weapon = if weaponId then self._deps.weapons[weaponId] else nil
	local remaining = if body.reloadEndsAt then math.max(0, body.reloadEndsAt - now) else nil
	local notice, marker = self._notice, self._marker
	return {
		health = body.health,
		maxHealth = body.maxHealth,
		weapon = weaponId,
		magazine = self:magazine(),
		reserve = if weaponId then body.reserve[weaponId] or 0 else 0,
		reloadRemaining = remaining,
		reloadFraction = if remaining and weapon
			then math.clamp(1 - remaining / weapon.reloadTime, 0, 1)
			else 0,
		canSwitch = #body.equipment > 1,
		notice = if notice and now < notice.expiresAt then notice.code else nil,
		marker = if marker and now < marker.expiresAt then (if marker.killed then "kill" else "hit") else nil,
		hurt = now < self._hurtUntil,
		spreadDegrees = if weapon then weapon.spreadDegrees else 0,
	}
end

return CombatClient
