--!strict
--[[
	Server-authoritative possession for one session.

	begin() validates a request and records a pending transfer. commit() validates again
	and swaps ownership. Everything from the second validation to the end of the engine
	step runs without yielding, so no other request can interleave.

	Engine access goes through the injected Engine table; tests supply a double.
]]

local AIHandoff = require("./AIHandoff")
local Consciousness = require("./Consciousness")
local HostRegistry = require("./HostRegistry")

type Body = HostRegistry.Body
type Consciousness = Consciousness.Consciousness

export type Engine = {
	-- True if the rig exists in the world, is alive and has the required rig type.
	isReady: (body: Body) -> boolean,
	distance: (source: Body, target: Body) -> number?,
	hasLineOfSight: (source: Body, target: Body) -> boolean,
	-- Gives the player's character and physics to a body. Errors on failure; must not yield.
	attach: (consciousnessId: string, body: Body) -> (),
	-- Returns a body's physics to the server. Errors on failure; must not yield.
	detach: (body: Body) -> (),
	-- Leaves the player with no character. Must not yield.
	release: (consciousnessId: string) -> (),
}

export type Settings = {
	range: number,
	cooldown: number,
	requireLineOfSight: boolean,
	pendingTimeout: number,
	requestBurst: number,
	requestsPerSecond: number,
	queryBurst: number,
	queriesPerSecond: number,
	recoveryAttempts: number,
}

export type Dependencies = {
	registry: HostRegistry.HostRegistry,
	handoff: AIHandoff.AIHandoff,
	engine: Engine,
	settings: Settings,
	isClassPermitted: (classId: string) -> boolean,
	now: () -> number,
	emit: (consciousnessId: string, event: { [string]: any }) -> (),
	log: (string) -> (),
}

type Pending = {
	id: string,
	consciousnessId: string,
	requestId: number,
	sourceId: string,
	sourceGeneration: number,
	targetId: string,
	targetGeneration: number,
	expiresAt: number,
}

-- What a client may know about a body it controls or may possess.
export type BodySummary = {
	bodyId: string,
	classId: string,
	health: number,
	maxHealth: number,
	infection: number,
	equipment: { string },
	ammo: { [string]: number },
	reserve: { [string]: number },
	equipped: string?,
	reloadRemaining: number?,
	generation: number, -- combat requests must name the current control period
	version: number,
}

export type Result = {
	ok: boolean,
	code: string?,
	transferId: string?,
}

local PossessionService = {}
PossessionService.__index = PossessionService

type Fields = {
	_deps: Dependencies,
	_consciousnesses: { [string]: Consciousness },
	_pending: { [string]: Pending },
	-- Bodies whose physics could not be returned to the server yet.
	_stranded: { [string]: boolean },
	_nextConsciousness: number,
	_nextTransfer: number,
	_closed: boolean,
}
export type PossessionService = typeof(setmetatable({} :: Fields, PossessionService))

local MAX_REQUEST_ID = 2 ^ 53
local MAX_ID_LENGTH = 128

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID_LENGTH
end

local function isRequestId(value: any): boolean
	return type(value) == "number" and value >= 1 and value < MAX_REQUEST_ID and value % 1 == 0
end

-- Runs a step that must finish without yielding. A yield counts as failure.
local function runWithoutYield(step: () -> ()): (boolean, string?)
	local thread = coroutine.create(step)
	local ok, err = coroutine.resume(thread)
	if not ok then
		return false, tostring(err)
	end
	if coroutine.status(thread) ~= "dead" then
		pcall(coroutine.close, thread)
		return false, "engine step yielded"
	end
	return true, nil
end

function PossessionService.new(deps: Dependencies): PossessionService
	return setmetatable(
		{
			_deps = deps,
			_consciousnesses = {},
			_pending = {},
			_stranded = {},
			_nextConsciousness = 1,
			_nextTransfer = 1,
			_closed = false,
		} :: Fields,
		PossessionService
	)
end

local function cooldownRemaining(self: PossessionService, who: Consciousness): number
	return math.max(0, who.cooldownEndsAt - self._deps.now())
end

local function summarize(self: PossessionService, body: Body): BodySummary
	local reload = body.state.reload
	return {
		bodyId = body.id,
		classId = body.classId,
		health = body.state.health,
		maxHealth = body.state.maxHealth,
		infection = body.state.infection,
		equipment = table.clone(body.state.equipment),
		ammo = table.clone(body.state.ammo),
		reserve = table.clone(body.state.reserve),
		equipped = body.state.equipped,
		reloadRemaining = if reload and reload.generation == body.generation
			then math.max(0, reload.endsAt - self._deps.now())
			else nil,
		generation = body.generation,
		version = body.state.version,
	}
end

-- Sends current state without advancing the revision.
local function send(self: PossessionService, who: Consciousness, event: { [string]: any })
	local body = self._deps.registry:bodyOf(who.id)
	event.sessionId = who.sessionId
	event.revision = who.revision
	event.phase = who.phase
	event.bodyId = if body then body.id else nil
	event.body = if body then summarize(self, body) else nil
	event.cooldownRemaining = cooldownRemaining(self, who)
	local ok, err = pcall(self._deps.emit, who.id, event)
	if not ok then
		self._deps.log(`event delivery failed for {who.id}: {err}`)
	end
end

local function emit(self: PossessionService, who: Consciousness, event: { [string]: any })
	who.revision += 1
	send(self, who, event)
end

local function clearPending(self: PossessionService, who: Consciousness)
	if who.pendingTransferId then
		self._pending[who.pendingTransferId] = nil
		who.pendingTransferId = nil
	end
end

local function detachSafely(self: PossessionService, body: Body): boolean
	local ok, err = runWithoutYield(function()
		self._deps.engine.detach(body)
	end)
	if not ok then
		self._deps.log(`detach failed for {body.id}: {err}`)
	end
	return ok
end

local function releaseCharacter(self: PossessionService, who: Consciousness)
	local ok, err = runWithoutYield(function()
		self._deps.engine.release(who.id)
	end)
	if not ok then
		self._deps.log(`release failed for {who.id}: {err}`)
	end
end

-- Hands a body nobody controls back to the server and AI. If its physics cannot be
-- returned, the body is disabled so neither AI nor another player can use it yet.
local function releaseBody(self: PossessionService, body: Body)
	if detachSafely(self, body) then
		self._deps.handoff:grant(body.id) -- no effect unless AI controls the body
	else
		self._deps.handoff:revoke(body.id)
		self._deps.registry:markUnavailable(body.id, "Disabled")
		self._stranded[body.id] = true
	end
end

local function loseControl(
	self: PossessionService,
	who: Consciousness,
	phase: Consciousness.Phase,
	reason: string
)
	clearPending(self, who)
	who.phase = phase
	emit(self, who, { type = "ControlLost", code = reason })
end

-- What other services may know about a consciousness. Nil once it has left.
function PossessionService.control(
	self: PossessionService,
	consciousnessId: string
): { sessionId: string, phase: string, transferPending: boolean }?
	local who = self._consciousnesses[consciousnessId]
	if self._closed or not who then
		return nil
	end
	return { sessionId = who.sessionId, phase = who.phase, transferPending = who.pendingTransferId ~= nil }
end

-- Bodies -----------------------------------------------------------------------------

-- With deferAI the caller grants AI itself once the rig is fully set up.
function PossessionService.addBody(
	self: PossessionService,
	spec: HostRegistry.BodySpec,
	deferAI: boolean?
): (Body?, string?)
	if self._closed then
		return nil, "session closed"
	end
	local body, err = self._deps.registry:register(spec)
	if body and not deferAI then
		self._deps.handoff:grant(body.id)
	end
	return body, err
end

-- Call when a body dies ("Dead") or its rig leaves the world ("Removed").
function PossessionService.bodyLost(self: PossessionService, bodyId: string, reason: "Dead" | "Removed")
	local registry = self._deps.registry
	local body = registry:get(bodyId)
	if not body then
		return
	end
	local controller = body.controller
	-- Death is reported by several signals; only the first one acts.
	if reason == "Dead" and controller.kind == "Unavailable" and controller.reason == "Dead" then
		return
	end
	self._deps.handoff:revoke(bodyId)
	if reason == "Removed" then
		registry:remove(bodyId)
	else
		registry:setHealth(bodyId, 0)
		registry:markUnavailable(bodyId, reason)
	end
	if controller.kind == "Player" then
		-- The former player's client must not keep simulating a dead body.
		if not detachSafely(self, body) then
			self._stranded[bodyId] = true
		end
		local who = self._consciousnesses[controller.consciousnessId]
		-- During a commit, commit() notices the loss itself and recovers.
		if who and who.phase ~= "Committing" then
			loseControl(self, who, "Disembodied", reason)
		end
	end
end

-- Consciousness ----------------------------------------------------------------------

function PossessionService.addConsciousness(self: PossessionService, userId: number): Consciousness
	assert(not self._closed, "session closed")
	local sessionId = self._deps.registry.sessionId
	local id = `{sessionId}:C{self._nextConsciousness}`
	self._nextConsciousness += 1
	local settings = self._deps.settings
	local who =
		Consciousness.new(id, sessionId, userId, settings.requestBurst, self._deps.now(), settings.queryBurst)
	self._consciousnesses[id] = who
	return who
end

-- Gives a consciousness that controls nothing a body controlled by AI.
local function takeControl(self: PossessionService, who: Consciousness, body: Body): boolean
	local deps = self._deps
	if not deps.engine.isReady(body) or not deps.registry:assignPlayer(body.id, who.id) then
		return false
	end
	deps.handoff:revoke(body.id)
	who.phase = "Committing"
	local ok, err = runWithoutYield(function()
		deps.engine.attach(who.id, body)
	end)
	if not ok or deps.registry:bodyOf(who.id) ~= body then
		deps.log(`could not give {body.id} to {who.id}: {err or "body lost"}`)
		deps.registry:releasePlayer(body.id)
		releaseCharacter(self, who)
		releaseBody(self, body)
		who.phase = "Disembodied"
		return false
	end
	who.phase = "Active"
	who.recovery = nil
	emit(self, who, { type = "ControlGranted" })
	return true
end

-- First control of a run. Not a transfer: no source body and no cooldown.
function PossessionService.embody(self: PossessionService, consciousnessId: string, bodyId: string): boolean
	local who, body = self._consciousnesses[consciousnessId], self._deps.registry:get(bodyId)
	if self._closed or not who or not body or who.phase ~= "Disembodied" then
		return false
	end
	return takeControl(self, who, body)
end

-- Retries cleanup that failed earlier. Cheap when nothing is pending; call periodically.
function PossessionService.reconcile(self: PossessionService)
	if self._closed then
		return
	end
	local registry = self._deps.registry
	for bodyId in table.clone(self._stranded) do
		local body = registry:get(bodyId)
		if not body then
			self._stranded[bodyId] = nil
		elseif detachSafely(self, body) then
			self._stranded[bodyId] = nil
			if registry:markAvailable(bodyId) then
				self._deps.handoff:grant(bodyId)
			end
		end
	end
	for _, who in self._consciousnesses do
		local recovery = who.recovery
		if
			who.phase == "Faulted"
			and recovery
			and recovery.attempts < self._deps.settings.recoveryAttempts
		then
			recovery.attempts += 1
			local body = registry:get(recovery.bodyId)
			if body and body.controller.kind == "AI" and not takeControl(self, who, body) then
				who.phase = "Faulted"
			end
		end
	end
end

-- Current state for a client that joined late or missed an event.
function PossessionService.snapshot(self: PossessionService, consciousnessId: string, queryId: number?)
	local who = self._consciousnesses[consciousnessId]
	if who then
		send(self, who, { type = "Snapshot", queryId = queryId, lastRequestId = who.lastRequestId })
	end
end

-- Ends a consciousness (player left). Its living body returns to AI unchanged.
function PossessionService.removeConsciousness(self: PossessionService, consciousnessId: string)
	local who = self._consciousnesses[consciousnessId]
	if not who then
		return
	end
	clearPending(self, who)
	self._consciousnesses[consciousnessId] = nil
	local body = self._deps.registry:bodyOf(consciousnessId)
	if body and self._deps.registry:releasePlayer(body.id) then
		releaseBody(self, body)
	end
end

-- Transfers --------------------------------------------------------------------------

-- Returns a rejection code, or nil if the transfer is currently allowed.
local function validate(self: PossessionService, who: Consciousness, source: Body?, target: Body?): string?
	local deps = self._deps
	if who.phase ~= "Active" then
		return "NotEmbodied"
	elseif not source or deps.registry:bodyOf(who.id) ~= source then
		return "SourceMismatch"
	elseif source.state.health <= 0 or not deps.engine.isReady(source) then
		return "SourceUnavailable"
	elseif deps.now() < who.cooldownEndsAt then
		return "OnCooldown"
	elseif not target or target.sessionId ~= who.sessionId then
		return "TargetNotFound"
	elseif target == source then
		return "TargetIsSource"
	elseif target.controller.kind == "Player" then
		return "TargetOccupied"
	elseif target.controller.kind ~= "AI" or target.state.health <= 0 or not deps.engine.isReady(target) then
		return "TargetUnavailable"
	elseif not deps.isClassPermitted(target.classId) then
		return "ClassNotPermitted"
	end
	local distance = deps.engine.distance(source, target)
	-- Written so that nil and NaN are rejected.
	if not distance or not (distance <= deps.settings.range) then
		return "OutOfRange"
	elseif deps.settings.requireLineOfSight and not deps.engine.hasLineOfSight(source, target) then
		return "Obstructed"
	end
	return nil
end

-- Token bucket. Returns the remaining tokens, or nil if the call must be refused.
local function refill(tokens: number, updatedAt: number, now: number, rate: number, burst: number): number?
	local available = math.min(burst, tokens + math.max(0, now - updatedAt) * rate)
	return if available >= 1 then available - 1 else nil
end

local function takeToken(self: PossessionService, who: Consciousness): boolean
	local settings, now = self._deps.settings, self._deps.now()
	local left =
		refill(who.requestTokens, who.tokensUpdatedAt, now, settings.requestsPerSecond, settings.requestBurst)
	if not left then
		return false
	end
	who.requestTokens, who.tokensUpdatedAt = left, now
	return true
end

local function takeQueryToken(self: PossessionService, who: Consciousness): boolean
	local settings, now = self._deps.settings, self._deps.now()
	local left =
		refill(who.queryTokens, who.queryTokensUpdatedAt, now, settings.queriesPerSecond, settings.queryBurst)
	if not left then
		return false
	end
	who.queryTokens, who.queryTokensUpdatedAt = left, now
	return true
end

local function reject(
	self: PossessionService,
	who: Consciousness,
	code: string,
	requestId: number?,
	transferId: string?
): Result
	emit(self, who, {
		type = "TransferRejected",
		code = code,
		requestId = requestId,
		transferId = transferId,
	})
	return { ok = false, code = code, transferId = transferId }
end

-- Validates a client request. On success the result carries a transferId for commit().
function PossessionService.begin(self: PossessionService, consciousnessId: string, request: any): Result
	local deps = self._deps
	local who = self._consciousnesses[consciousnessId]
	if self._closed or not who then
		return { ok = false, code = "SessionClosed" }
	end
	if not takeToken(self, who) then
		return { ok = false, code = "RateLimited" } -- no reply, so spam is not amplified
	end
	if
		type(request) ~= "table"
		or not isRequestId(request.requestId)
		or not isId(request.sessionId)
		or not isId(request.sourceBodyId)
		or not isId(request.targetBodyId)
	then
		return reject(self, who, "InvalidRequest")
	end

	local requestId: number = request.requestId
	if requestId <= who.lastRequestId then
		return reject(self, who, "StaleRequest", requestId)
	end
	who.lastRequestId = requestId
	if request.sessionId ~= who.sessionId then
		return reject(self, who, "SessionMismatch", requestId)
	end

	local waiting = if who.pendingTransferId then self._pending[who.pendingTransferId] else nil
	if waiting and deps.now() <= waiting.expiresAt then
		return reject(self, who, "TransferInProgress", requestId)
	end
	clearPending(self, who)

	local source = deps.registry:get(request.sourceBodyId)
	local target = deps.registry:get(request.targetBodyId)
	local code = validate(self, who, source, target)
	if code then
		return reject(self, who, code, requestId)
	end
	assert(source and target, "validated bodies are missing")

	local transferId = `{who.sessionId}:T{self._nextTransfer}`
	self._nextTransfer += 1
	self._pending[transferId] = {
		id = transferId,
		consciousnessId = who.id,
		requestId = requestId,
		sourceId = source.id,
		sourceGeneration = source.generation,
		targetId = target.id,
		targetGeneration = target.generation,
		expiresAt = deps.now() + deps.settings.pendingTimeout,
	}
	who.pendingTransferId = transferId
	return { ok = true, transferId = transferId }
end

-- Restores the original host after a failed engine step. Each engine call is attempted
-- independently, so one failure cannot skip the rest. If the source cannot be restored,
-- the player is left controlling nothing rather than in a half-owned state.
local function rollBack(self: PossessionService, who: Consciousness, source: Body, target: Body)
	local deps = self._deps
	if deps.registry:bodyOf(who.id) == target then
		deps.registry:releasePlayer(target.id)
	end
	local restored = deps.registry:assignPlayer(source.id, who.id)
	if restored then
		local ok, err = runWithoutYield(function()
			deps.engine.attach(who.id, source)
		end)
		if not ok then
			deps.log(`rollback failed for {who.id}: {err}`)
		end
		restored = ok and deps.registry:bodyOf(who.id) == source
	end
	releaseBody(self, target)
	if restored then
		who.phase = "Active"
		return
	end

	if deps.registry:bodyOf(who.id) == source then
		deps.registry:releasePlayer(source.id)
	end
	releaseCharacter(self, who)
	releaseBody(self, source)
	if deps.registry:get(source.id) == source and source.state.health > 0 then
		who.recovery = { bodyId = source.id, attempts = 0 }
		loseControl(self, who, "Faulted", "RollbackFailed")
	else
		loseControl(self, who, "Disembodied", "SourceLost")
	end
end

-- Completes a pending transfer exactly once.
function PossessionService.commit(self: PossessionService, transferId: string): Result
	local deps = self._deps
	local pending = self._pending[transferId]
	local who = if pending then self._consciousnesses[pending.consciousnessId] else nil
	if self._closed or not pending or not who then
		return { ok = false, code = "UnknownTransfer", transferId = transferId }
	end
	clearPending(self, who)

	if deps.now() > pending.expiresAt then
		return reject(self, who, "TransferExpired", pending.requestId, transferId)
	end
	local source, target = deps.registry:get(pending.sourceId), deps.registry:get(pending.targetId)
	local code = validate(self, who, source, target)
	if code then
		return reject(self, who, code, pending.requestId, transferId)
	end
	assert(source and target, "validated bodies are missing")
	if source.generation ~= pending.sourceGeneration or target.generation ~= pending.targetGeneration then
		return reject(self, who, "TargetChanged", pending.requestId, transferId)
	end

	-- Nothing below may yield until ownership is settled.
	who.phase = "Committing"
	deps.handoff:revoke(target.id)
	local ok = deps.registry:transfer(who.id, source.id, target.id)
	local err: string? = if ok then nil else "ownership swap refused"
	if ok then
		ok, err = runWithoutYield(function()
			deps.engine.attach(who.id, target)
			deps.engine.detach(source)
		end)
		if ok and deps.registry:bodyOf(who.id) ~= target then
			ok, err = false, "target lost during transfer"
		end
		if not ok then
			rollBack(self, who, source, target)
		end
	else
		who.phase = "Active"
		deps.handoff:grant(target.id)
	end
	if not ok then
		deps.log(`transfer {transferId} failed: {err}`)
		return reject(self, who, "TransferFailed", pending.requestId, transferId)
	end

	who.phase = "Active"
	who.cooldownEndsAt = deps.now() + deps.settings.cooldown
	deps.handoff:grant(source.id)
	emit(self, who, {
		type = "TransferCommitted",
		requestId = pending.requestId,
		transferId = transferId,
		previousBodyId = source.id,
	})
	return { ok = true, transferId = transferId }
end

-- Handles one client request from start to finish.
function PossessionService.request(self: PossessionService, consciousnessId: string, request: any): Result
	local result = self:begin(consciousnessId, request)
	if not result.ok then
		return result
	end
	return self:commit(result.transferId :: string)
end

-- Read-only client queries: state sync, or which hosts may be possessed right now.
-- Invalid or excessive queries get no reply.
function PossessionService.query(self: PossessionService, consciousnessId: string, payload: any): Result
	local who = self._consciousnesses[consciousnessId]
	if self._closed or not who then
		return { ok = false, code = "SessionClosed" }
	end
	if not takeQueryToken(self, who) then
		return { ok = false, code = "RateLimited" }
	end
	if type(payload) ~= "table" or not isRequestId(payload.queryId) then
		return { ok = false, code = "InvalidRequest" }
	end

	if payload.kind == "Sync" then
		self:snapshot(consciousnessId, payload.queryId)
		return { ok = true }
	elseif payload.kind ~= "Targets" then
		return { ok = false, code = "InvalidRequest" }
	end

	local source = self._deps.registry:bodyOf(who.id)
	local targets: { BodySummary } = {}
	local code: string? = nil
	if who.phase ~= "Active" or not source then
		code = "NotEmbodied"
	elseif self._deps.now() < who.cooldownEndsAt then
		code = "OnCooldown"
	else
		for _, body in self._deps.registry:all() do
			if body ~= source and not validate(self, who, source, body) then
				table.insert(targets, summarize(self, body))
			end
		end
	end
	send(self, who, { type = "Targets", queryId = payload.queryId, targets = targets, code = code })
	return { ok = true }
end

-- Ends the session: every lease, pending transfer and record is dropped.
function PossessionService.close(self: PossessionService)
	self._closed = true
	table.clear(self._pending)
	table.clear(self._stranded)
	table.clear(self._consciousnesses)
	for _, body in self._deps.registry:all() do
		self._deps.handoff:revoke(body.id)
		self._deps.registry:remove(body.id)
	end
end

return PossessionService
