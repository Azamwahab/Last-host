--!strict
--[[
	Client view of possession. Pure logic: it never decides ownership or eligibility, it
	only mirrors what the server reports and sends requests.

	Adapters feed it server events, a clock tick and the list of visible candidates, and
	react to the notifications it raises.

	During an emergency targeting is always open and is judged by the server from where the
	host died. The countdowns here are estimates for display and never decide anything.
]]

export type Settings = {
	targetingTimeout: number,
	targetRefresh: number,
	requestTimeout: number,
	syncRetry: number,
	idleSyncRetry: number,
	readyRetry: number,
	mismatchGrace: number,
	emergencySyncRetry: number,
	emergencyRequestTimeout: number,
	deathSyncDelay: number,
	restartTimeout: number,
}

export type Summary = {
	bodyId: string,
	classId: string,
	health: number,
	maxHealth: number,
	infection: number,
	equipment: { string },
	ammo: { [string]: number },
}

export type Vec = { x: number, y: number, z: number }

export type Emergency = { id: string, bodyId: string, endsAt: number, window: number }

export type Result = {
	cause: string,
	survivedSeconds: number,
	possessions: number,
	rescues: number,
	infectedDefeated: number,
	survivors: number,
}

export type Mission = { state: string, endsAt: number, infectedLeft: number }

export type Notification =
	{ kind: "transferStarted", targetId: string }
	| { kind: "transferFailed", code: string }
	-- previousBodyId is also the dead host after a rescue.
	| { kind: "controlChanged", bodyId: string?, previousBodyId: string? }
	-- The camera must stop following a host: anchor is where it died, if known.
	| { kind: "disembodied", anchor: Vec? }
	| { kind: "sessionChanged" }

export type Dependencies = {
	settings: Settings,
	now: () -> number,
	sendRequest: (payload: { [string]: any }) -> (),
	sendQuery: (payload: { [string]: any }) -> (),
	sendRestart: (payload: { [string]: any }) -> (),
	notify: (notification: Notification) -> (),
}

export type Targeting = {
	open: boolean,
	targets: { [string]: Summary },
	order: { string }, -- visible candidates, best first
	selectedId: string?,
	manual: boolean, -- the player cycled; stop following the aim
	expiresAt: number,
	nextRefreshAt: number,
	openQueryId: number,
	appliedQueryId: number,
}

export type State = {
	sessionId: string?,
	revision: number,
	phase: string, -- "Syncing", "Disembodied", "Active", "Faulted", "Emergency", "Failed" or "Completed"
	body: Summary?,
	hadBody: boolean, -- false until a first host has been controlled
	cooldownEndsAt: number,
	pending: { requestId: number, targetId: string, sentAt: number }?,
	targeting: Targeting,
	emergency: Emergency?,
	result: Result?,
	mission: Mission?,
	restartSentAt: number?, -- waiting for the next session
	notice: { code: string, expiresAt: number }?,
	lastRequest: { [string]: any }?,
}

local NOTICE_SECONDS = 2.5

local PossessionClient = {}
PossessionClient.__index = PossessionClient

type Fields = {
	state: State,
	_deps: Dependencies,
	_nextRequestId: number,
	_nextQueryId: number,
	_nextSyncAt: number,
	_nextReadyAt: number,
	_mismatchSince: number?,
	_retired: { [string]: boolean }, -- sessions replaced by a restart
}
export type PossessionClient = typeof(setmetatable({} :: Fields, PossessionClient))

local function closedTargeting(): Targeting
	return {
		open = false,
		targets = {},
		order = {},
		selectedId = nil,
		manual = false,
		expiresAt = 0,
		nextRefreshAt = 0,
		openQueryId = 0,
		appliedQueryId = 0,
	}
end

function PossessionClient.new(deps: Dependencies): PossessionClient
	return setmetatable(
		{
			state = {
				sessionId = nil,
				revision = -1,
				phase = "Syncing",
				body = nil,
				hadBody = false,
				cooldownEndsAt = 0,
				pending = nil,
				targeting = closedTargeting(),
				emergency = nil,
				result = nil,
				mission = nil,
				restartSentAt = nil,
				notice = nil,
				lastRequest = nil,
			} :: State,
			_deps = deps,
			_nextRequestId = 1,
			_nextQueryId = 1,
			_nextSyncAt = 0,
			_nextReadyAt = 0,
			_mismatchSince = nil,
			_retired = {},
		} :: Fields,
		PossessionClient
	)
end

function PossessionClient.cooldownRemaining(self: PossessionClient): number
	return math.max(0, self.state.cooldownEndsAt - self._deps.now())
end

-- Estimated seconds left to be rescued, or nil outside an emergency.
function PossessionClient.emergencyRemaining(self: PossessionClient): number?
	local emergency = self.state.emergency
	return if emergency then math.max(0, emergency.endsAt - self._deps.now()) else nil
end

-- Estimated seconds left to survive, or nil before the server has said anything. The clock
-- stands still until the mission runs and after it is over.
function PossessionClient.missionRemaining(self: PossessionClient): number?
	local mission = self.state.mission
	return if mission then math.max(0, mission.endsAt - self._deps.now()) else nil
end

local function setNotice(self: PossessionClient, code: string)
	self.state.notice = { code = code, expiresAt = self._deps.now() + NOTICE_SECONDS }
end

local function nextQueryId(self: PossessionClient): number
	local id = self._nextQueryId
	self._nextQueryId += 1
	return id
end

function PossessionClient.requestSync(self: PossessionClient)
	local settings = self._deps.settings
	local phase = self.state.phase
	local delay = if phase == "Syncing"
		then settings.syncRetry
		elseif phase == "Emergency" then settings.emergencySyncRetry
		else settings.idleSyncRetry
	self._nextSyncAt = self._deps.now() + delay
	self._deps.sendQuery({ kind = "Sync", queryId = nextQueryId(self) })
end

function PossessionClient.start(self: PossessionClient)
	self:requestSync()
end

-- Selection ---------------------------------------------------------------------------

-- Closes targeting. In an emergency there is nothing to go back to, so it only drops a
-- manual choice and lets the best candidate be selected again.
function PossessionClient.cancel(self: PossessionClient)
	local targeting = self.state.targeting
	if self.state.phase == "Emergency" and targeting.open then
		targeting.manual = false
		targeting.selectedId = targeting.order[1]
		return
	end
	self.state.targeting = closedTargeting()
end

local function refreshTargets(self: PossessionClient): number
	local queryId = nextQueryId(self)
	self.state.targeting.nextRefreshAt = self._deps.now() + self._deps.settings.targetRefresh
	self._deps.sendQuery({ kind = "Targets", queryId = queryId })
	return queryId
end

local function openTargeting(self: PossessionClient, expiresAt: number)
	local targeting = closedTargeting()
	self.state.targeting = targeting
	targeting.open = true
	targeting.expiresAt = expiresAt
	targeting.openQueryId = refreshTargets(self)
end

-- Whatever closed targeting (a rejection, a timeout, a missed event), an emergency with
-- time left reopens it.
local function keepEmergencyTargeting(self: PossessionClient)
	local state = self.state
	local emergency = state.emergency
	if
		state.phase == "Emergency"
		and emergency
		and not state.pending
		and not state.targeting.open
		and self._deps.now() < emergency.endsAt
	then
		openTargeting(self, math.huge)
	end
end

function PossessionClient.requestTarget(self: PossessionClient, targetId: string): boolean
	local state = self.state
	local body = state.body
	local emergency = if state.phase == "Emergency" then state.emergency else nil
	if state.pending then
		return false -- one transfer at a time
	end
	local sourceId = if emergency
		then emergency.bodyId
		elseif state.phase == "Active" and body then body.bodyId
		else nil
	if not sourceId or not state.sessionId then
		setNotice(self, "NotEmbodied")
		return false
	end
	if not emergency and self:cooldownRemaining() > 0 then
		setNotice(self, "OnCooldown")
		return false
	end

	local requestId = self._nextRequestId
	self._nextRequestId += 1
	local payload = {
		requestId = requestId,
		sessionId = state.sessionId,
		sourceBodyId = sourceId,
		targetBodyId = targetId,
		emergencyId = if emergency then emergency.id else nil,
	}
	state.pending = { requestId = requestId, targetId = targetId, sentAt = self._deps.now() }
	state.lastRequest = payload
	state.notice = nil
	state.targeting = closedTargeting()
	self._deps.notify({ kind = "transferStarted", targetId = targetId })
	self._deps.sendRequest(payload)
	return true
end

function PossessionClient.confirm(self: PossessionClient)
	local targeting = self.state.targeting
	if not targeting.open then
		return
	end
	local selected = targeting.selectedId
	if selected then
		self:requestTarget(selected)
	else
		setNotice(self, "NoTarget")
	end
end

-- The single possession control: opens targeting, then confirms the selection.
function PossessionClient.press(self: PossessionClient)
	local state = self.state
	if state.pending then
		return
	end
	if state.targeting.open then
		self:confirm()
		return
	end
	if state.phase ~= "Active" then
		setNotice(self, "NotEmbodied")
	elseif self:cooldownRemaining() > 0 then
		setNotice(self, "OnCooldown")
	else
		state.notice = nil
		openTargeting(self, self._deps.now() + self._deps.settings.targetingTimeout)
	end
end

function PossessionClient.cycle(self: PossessionClient)
	local targeting = self.state.targeting
	local count = #targeting.order
	if not targeting.open or count == 0 then
		return
	end
	local index = table.find(targeting.order, targeting.selectedId or "") or 0
	targeting.selectedId = targeting.order[index % count + 1]
	targeting.manual = true
	if self.state.phase ~= "Emergency" then
		targeting.expiresAt = self._deps.now() + self._deps.settings.targetingTimeout
	end
end

-- Ordered ids of server-eligible hosts the camera can actually see, best first.
function PossessionClient.setCandidates(self: PossessionClient, orderedIds: { string })
	local targeting = self.state.targeting
	if not targeting.open then
		return
	end
	local order: { string } = {}
	for _, id in orderedIds do
		if targeting.targets[id] then
			table.insert(order, id)
		end
	end
	targeting.order = order
	if targeting.manual and table.find(order, targeting.selectedId or "") then
		return
	end
	targeting.manual = false
	targeting.selectedId = order[1]
end

-- Restart -----------------------------------------------------------------------------

function PossessionClient.isRestarting(self: PossessionClient): boolean
	return self.state.restartSentAt ~= nil
end

-- The run has ended for this player, one way or the other.
function PossessionClient.isOver(self: PossessionClient): boolean
	return self.state.phase == "Failed" or self.state.phase == "Completed"
end

-- Asks for a new run. Only a finished run has one, and only one request waits at a time.
function PossessionClient.restart(self: PossessionClient): boolean
	local state = self.state
	if not self:isOver() or state.restartSentAt or not state.sessionId then
		return false
	end
	state.restartSentAt = self._deps.now()
	state.notice = nil
	self._deps.sendRestart({ sessionId = state.sessionId })
	return true
end

-- Server events -----------------------------------------------------------------------

local function applyEmergency(self: PossessionClient, data: any)
	local state = self.state
	if not data then
		state.emergency = nil
		return
	end
	local endsAt = self._deps.now() + data.remaining
	local known = state.emergency
	if known and known.id == data.id then
		-- A late message overstates the time left, so the estimate may only shrink.
		known.endsAt = math.min(known.endsAt, endsAt)
	else
		state.emergency = {
			id = data.id,
			bodyId = data.bodyId,
			endsAt = endsAt,
			window = math.max(data.remaining, 0.1),
		}
	end
end

local function applyMission(self: PossessionClient, data: any)
	local state = self.state
	if type(data) ~= "table" then
		return
	end
	local endsAt = self._deps.now() + data.remaining
	local known = state.mission
	-- Small differences are network delay; following them would make the clock stutter.
	if known and known.state == data.state and math.abs(known.endsAt - endsAt) < 0.5 then
		endsAt = known.endsAt
	end
	state.mission = { state = data.state, endsAt = endsAt, infectedLeft = data.infectedLeft }
end

local function applyState(self: PossessionClient, event: any)
	local state = self.state
	local previous = if state.body
		then state.body.bodyId
		elseif state.emergency then state.emergency.bodyId
		else nil
	local hadControl = state.body ~= nil
	local previousPhase, previousEmergency = state.phase, state.emergency
	state.revision = event.revision
	state.phase = event.phase
	state.body = event.body
	state.hadBody = state.hadBody or state.body ~= nil
	state.cooldownEndsAt = self._deps.now() + event.cooldownRemaining
	applyEmergency(self, if event.phase == "Emergency" then event.emergency else nil)
	state.result = if self:isOver() then event.result else nil
	if not self:isOver() then
		state.restartSentAt = nil
	end

	local current = if state.body then state.body.bodyId else nil
	local controlChanged = current ~= (if hadControl then previous else nil)
	if controlChanged or state.phase ~= previousPhase or state.emergency ~= previousEmergency then
		state.targeting = closedTargeting()
	end
	if controlChanged then
		self._mismatchSince = nil
		self._deps.notify({ kind = "controlChanged", bodyId = current, previousBodyId = previous })
	end
	local lost = state.phase == "Emergency" or self:isOver()
	if lost and (state.phase ~= previousPhase or state.emergency ~= previousEmergency) then
		self._deps.notify({
			kind = "disembodied",
			anchor = if event.emergency then event.emergency.anchor else nil,
		})
	end
	keepEmergencyTargeting(self)
end

local function fail(self: PossessionClient, code: string)
	self.state.pending = nil
	setNotice(self, code)
	self._deps.notify({ kind = "transferFailed", code = code })
	keepEmergencyTargeting(self)
end

local function isEvent(event: any): boolean
	return type(event) == "table"
		and type(event.type) == "string"
		and type(event.sessionId) == "string"
		and type(event.revision) == "number"
		and type(event.phase) == "string"
		and type(event.cooldownRemaining) == "number"
end

function PossessionClient.handle(self: PossessionClient, event: any)
	if not isEvent(event) then
		return
	end
	local state = self.state
	if self._retired[event.sessionId] then
		return -- nothing from before a restart may touch the current run
	end
	if state.sessionId ~= event.sessionId then
		-- Adopt a session from the first message, or from a snapshot that replaces it.
		if state.sessionId ~= nil and event.type ~= "Snapshot" then
			self:requestSync()
			return
		end
		if state.sessionId then
			self._retired[state.sessionId] = true
			self._deps.notify({ kind = "sessionChanged" })
		end
		state.sessionId = event.sessionId
		state.revision = -1
		state.phase = "Syncing"
		state.pending = nil
		state.notice = nil
		state.lastRequest = nil
		state.hadBody = false
		state.emergency = nil
		state.result = nil
		state.mission = nil
		state.restartSentAt = nil
		state.targeting = closedTargeting()
		self._nextRequestId = 1
		self._mismatchSince = nil
	end

	if event.revision >= state.revision then
		applyMission(self, event.mission)
	end
	if event.type == "Mission" then
		return
	end

	if event.type == "Targets" then
		local targeting = state.targeting
		if
			not targeting.open
			or event.revision < state.revision
			or type(event.queryId) ~= "number"
			or event.queryId < targeting.openQueryId
			or event.queryId <= targeting.appliedQueryId
		then
			return
		end
		targeting.appliedQueryId = event.queryId
		targeting.targets = {}
		for _, summary in event.targets or {} do
			targeting.targets[summary.bodyId] = summary
		end
		if event.code then
			setNotice(self, event.code)
			state.targeting = closedTargeting()
		end
		return
	end

	if event.type == "RestartRejected" then
		if state.restartSentAt then
			state.restartSentAt = nil
			setNotice(self, event.code or "RestartFailed")
			self:requestSync()
		end
		return
	end

	if event.type == "Snapshot" then
		if event.revision < state.revision then
			return
		end
		local lastRequestId = event.lastRequestId or 0
		self._nextRequestId = math.max(self._nextRequestId, lastRequestId + 1)
		local pending = state.pending
		if pending and lastRequestId >= pending.requestId then
			state.pending = nil -- the server handled it; this state reflects the outcome
		end
		local wasPending = pending ~= nil and state.pending == nil
		local before = if state.body then state.body.bodyId else nil
		applyState(self, event)
		if wasPending and before == (if state.body then state.body.bodyId else nil) then
			self._deps.notify({ kind = "transferFailed", code = "Resynced" })
		end
		return
	end

	if event.revision <= state.revision then
		return
	end
	local missed = state.revision >= 0 and event.revision > state.revision + 1
	local pending = state.pending
	local answersPending = pending ~= nil and event.requestId == pending.requestId
	if answersPending and event.type == "TransferCommitted" then
		state.pending = nil
		state.notice = nil
	end
	applyState(self, event)
	if answersPending and event.type == "TransferRejected" then
		fail(self, event.code or "TransferFailed")
		if event.code == "StaleRequest" then
			missed = true -- another sender used the sequence; learn where it is
		end
	elseif event.type == "ControlLost" or event.type == "EmergencyStarted" or self:isOver() then
		if state.pending then
			-- Meant for the control that just ended; the server will refuse it.
			state.pending = nil
			self._deps.notify({ kind = "transferFailed", code = event.code or "ControlLost" })
		end
		if event.type == "ControlLost" then
			setNotice(self, event.code or "ControlLost")
		end
		keepEmergencyTargeting(self)
	end
	if missed then
		self:requestSync()
	end
end

-- Tells the server that the player can see and act, until it answers with a started run.
local function reportReady(self: PossessionClient, characterBodyId: string?, now: number)
	local state = self.state
	local waiting = state.mission and state.mission.state == "Waiting"
	if
		waiting
		and state.phase == "Active"
		and state.body
		and characterBodyId == state.body.bodyId
		and now >= self._nextReadyAt
	then
		self._nextReadyAt = now + self._deps.settings.readyRetry
		self._deps.sendQuery({ kind = "Ready", queryId = nextQueryId(self), sessionId = state.sessionId })
	end
end

-- Call several times a second. characterBodyId is the rig the engine says is ours, given
-- only once it is really in the world; hostDead is true if that rig is seen dead here;
-- loading is true while the place itself is still arriving.
function PossessionClient.update(
	self: PossessionClient,
	characterBodyId: string?,
	hostDead: boolean?,
	loading: boolean?
)
	local state, settings, now = self.state, self._deps.settings, self._deps.now()

	if state.notice and now >= state.notice.expiresAt then
		state.notice = nil
	end

	local requestTimeout = if state.phase == "Emergency"
		then settings.emergencyRequestTimeout
		else settings.requestTimeout
	if state.pending and now - state.pending.sentAt > requestTimeout then
		fail(self, "Timeout")
		self:requestSync()
	end

	if state.restartSentAt and now - state.restartSentAt > settings.restartTimeout then
		state.restartSentAt = nil
		setNotice(self, "Timeout")
		self:requestSync()
	end

	if not loading then
		reportReady(self, characterBodyId, now)
	end
	if state.phase ~= "Active" then
		if now >= self._nextSyncAt then
			self:requestSync()
		end
	elseif hostDead then
		-- A death the server has not told us about is worth asking for soon.
		local since = self._mismatchSince or now
		self._mismatchSince = since
		if now - since > settings.deathSyncDelay then
			self._mismatchSince = now
			self:requestSync()
		end
	elseif not state.pending and state.body and characterBodyId ~= state.body.bodyId then
		local since = self._mismatchSince or now
		self._mismatchSince = since
		if now - since > settings.mismatchGrace then
			self._mismatchSince = now
			self:requestSync()
		end
	else
		self._mismatchSince = nil
	end

	keepEmergencyTargeting(self)
	local targeting = state.targeting
	if targeting.open then
		if now >= targeting.expiresAt then
			state.targeting = closedTargeting()
		elseif now >= targeting.nextRefreshAt then
			refreshTargets(self)
		end
	end
end

return PossessionClient
