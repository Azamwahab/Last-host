--!strict
--[[
	Client view of possession. Pure logic: it never decides ownership or eligibility, it
	only mirrors what the server reports and sends requests.

	Adapters feed it server events, a clock tick and the list of visible candidates, and
	react to the notifications it raises.
]]

export type Settings = {
	targetingTimeout: number,
	targetRefresh: number,
	requestTimeout: number,
	syncRetry: number,
	idleSyncRetry: number,
	mismatchGrace: number,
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

export type Notification =
	{ kind: "transferStarted", targetId: string }
	| { kind: "transferFailed", code: string }
	| { kind: "controlChanged", bodyId: string?, previousBodyId: string? }

export type Dependencies = {
	settings: Settings,
	now: () -> number,
	sendRequest: (payload: { [string]: any }) -> (),
	sendQuery: (payload: { [string]: any }) -> (),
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
	phase: string, -- "Syncing", "Disembodied", "Active" or "Faulted"
	body: Summary?,
	hadBody: boolean, -- false until a first host has been controlled
	cooldownEndsAt: number,
	pending: { requestId: number, targetId: string, sentAt: number }?,
	targeting: Targeting,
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
	_mismatchSince: number?,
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
				notice = nil,
				lastRequest = nil,
			} :: State,
			_deps = deps,
			_nextRequestId = 1,
			_nextQueryId = 1,
			_nextSyncAt = 0,
			_mismatchSince = nil,
		} :: Fields,
		PossessionClient
	)
end

function PossessionClient.cooldownRemaining(self: PossessionClient): number
	return math.max(0, self.state.cooldownEndsAt - self._deps.now())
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
	local delay = if self.state.phase == "Syncing" then settings.syncRetry else settings.idleSyncRetry
	self._nextSyncAt = self._deps.now() + delay
	self._deps.sendQuery({ kind = "Sync", queryId = nextQueryId(self) })
end

function PossessionClient.start(self: PossessionClient)
	self:requestSync()
end

-- Selection ---------------------------------------------------------------------------

function PossessionClient.cancel(self: PossessionClient)
	self.state.targeting = closedTargeting()
end

local function refreshTargets(self: PossessionClient): number
	local queryId = nextQueryId(self)
	self.state.targeting.nextRefreshAt = self._deps.now() + self._deps.settings.targetRefresh
	self._deps.sendQuery({ kind = "Targets", queryId = queryId })
	return queryId
end

function PossessionClient.requestTarget(self: PossessionClient, targetId: string): boolean
	local state = self.state
	local body = state.body
	if state.pending then
		return false -- one transfer at a time
	end
	if state.phase ~= "Active" or not body or not state.sessionId then
		setNotice(self, "NotEmbodied")
		return false
	end
	if self:cooldownRemaining() > 0 then
		setNotice(self, "OnCooldown")
		return false
	end

	local requestId = self._nextRequestId
	self._nextRequestId += 1
	local payload = {
		requestId = requestId,
		sessionId = state.sessionId,
		sourceBodyId = body.bodyId,
		targetBodyId = targetId,
	}
	state.pending = { requestId = requestId, targetId = targetId, sentAt = self._deps.now() }
	state.lastRequest = payload
	state.notice = nil
	self:cancel()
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
		state.targeting = closedTargeting()
		state.targeting.open = true
		state.targeting.expiresAt = self._deps.now() + self._deps.settings.targetingTimeout
		state.targeting.openQueryId = refreshTargets(self)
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
	targeting.expiresAt = self._deps.now() + self._deps.settings.targetingTimeout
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

-- Server events -----------------------------------------------------------------------

local function applyState(self: PossessionClient, event: any)
	local state = self.state
	local previous = if state.body then state.body.bodyId else nil
	state.revision = event.revision
	state.phase = event.phase
	state.body = event.body
	state.hadBody = state.hadBody or state.body ~= nil
	state.cooldownEndsAt = self._deps.now() + event.cooldownRemaining
	local current = if state.body then state.body.bodyId else nil
	if current ~= previous then
		self:cancel()
		self._mismatchSince = nil
		self._deps.notify({ kind = "controlChanged", bodyId = current, previousBodyId = previous })
	end
end

local function fail(self: PossessionClient, code: string)
	self.state.pending = nil
	setNotice(self, code)
	self._deps.notify({ kind = "transferFailed", code = code })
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
	if state.sessionId ~= event.sessionId then
		-- Adopt a session from the first message, or from a snapshot that replaces it.
		if state.sessionId ~= nil and event.type ~= "Snapshot" then
			self:requestSync()
			return
		end
		state.sessionId = event.sessionId
		state.revision = -1
		state.pending = nil
		self._nextRequestId = 1
		self:cancel()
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
			self:cancel()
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
	elseif event.type == "ControlLost" then
		if state.pending then
			state.pending = nil
			self._deps.notify({ kind = "transferFailed", code = event.code or "ControlLost" })
		end
		self:cancel()
		setNotice(self, event.code or "ControlLost")
	end
	if missed then
		self:requestSync()
	end
end

-- Call several times a second. characterBodyId is the rig the engine says is ours.
function PossessionClient.update(self: PossessionClient, characterBodyId: string?)
	local state, settings, now = self.state, self._deps.settings, self._deps.now()

	if state.notice and now >= state.notice.expiresAt then
		state.notice = nil
	end

	if state.pending and now - state.pending.sentAt > settings.requestTimeout then
		fail(self, "Timeout")
		self:requestSync()
	end

	if state.phase ~= "Active" then
		if now >= self._nextSyncAt then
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

	local targeting = state.targeting
	if targeting.open then
		if now >= targeting.expiresAt then
			self:cancel()
		elseif now >= targeting.nextRefreshAt then
			refreshTargets(self)
		end
	end
end

return PossessionClient
