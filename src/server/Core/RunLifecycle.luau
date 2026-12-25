--!strict
--[[
	Which session is current, and when a finished one may be replaced. Pure logic: sessions,
	threads and players are reached through the injected dependencies.

	A restart never cleans a session for reuse. It opens a new one, retires the old one,
	and gives every callback of the old one nothing to act on.
]]

export type Session = {
	id: string,
	-- Yields. False if the player ended up without a body.
	addPlayer: (self: any, player: any) -> boolean,
	removePlayer: (self: any, player: any) -> (),
	phaseOf: (self: any, player: any) -> string?,
	tell: (self: any, player: any, event: { [string]: any }) -> (),
	-- Fails every player and empties the arena, but keeps answering them.
	abort: (self: any, cause: string) -> (),
	-- Nobody should start playing in it any more: aborted, closed, or its mission has begun.
	isSpent: (self: any) -> boolean,
	close: (self: any) -> (),
}

export type Settings = { restartInterval: number, startTimeout: number }

export type Dependencies = {
	settings: Settings,
	open: () -> Session, -- must not yield
	populate: (session: any) -> boolean, -- yields; false if the encounter is not playable
	ready: (session: any) -> (),
	spawn: (step: () -> ()) -> (),
	now: () -> number,
	log: (string) -> (),
}

-- "Over" means that every player has failed or completed the run.
export type State = "Idle" | "Starting" | "Active" | "Over" | "Closed"

type Start = { at: number, waiting: number, populated: boolean, admitted: number, expected: number }

local RunLifecycle = {}
RunLifecycle.__index = RunLifecycle

type Fields = {
	session: Session?,
	restarts: number,
	_deps: Dependencies,
	_members: { any }, -- in join order; the first one owns the run
	_requestedAt: { [any]: number },
	_starting: Start?,
	_closed: boolean,
}
export type RunLifecycle = typeof(setmetatable({} :: Fields, RunLifecycle))

function RunLifecycle.new(deps: Dependencies): RunLifecycle
	return setmetatable(
		{
			session = nil,
			restarts = 0,
			_deps = deps,
			_members = {},
			_requestedAt = {},
			_starting = nil,
			_closed = false,
		} :: Fields,
		RunLifecycle
	)
end

local function closeSession(self: RunLifecycle, session: Session)
	local ok, err = pcall(function()
		session:close()
	end)
	if not ok then
		self._deps.log(`closing session {session.id} failed: {err}`)
	end
end

local function finish(self: RunLifecycle, session: Session, start: Start)
	self._starting = nil
	if start.populated and (start.admitted > 0 or start.expected == 0) then
		self._deps.ready(session)
	else
		self._deps.log(`session {session.id} could not start`)
		session:abort("StartFailed")
	end
end

-- Replaces the current session. The new one is opened first, so a failure to open leaves
-- the old one, and its restart button, in place.
local function launch(self: RunLifecycle): boolean
	local deps = self._deps
	local ok, result = pcall(deps.open)
	if not ok then
		deps.log(`could not open a session: {result}`)
		return false
	end
	local session: Session, old = result, self.session
	self.session = session
	if old then
		closeSession(self, old)
	end

	local members = table.clone(self._members)
	local start: Start = {
		at = deps.now(),
		waiting = #members + 1,
		populated = false,
		admitted = 0,
		expected = #members,
	}
	self._starting = start
	-- Each step may finish much later. Only the start that is still current may act on it.
	local function run(step: () -> boolean, succeeded: () -> ())
		deps.spawn(function()
			local stepOk, value = pcall(step)
			if not stepOk then
				deps.log(`session start step failed: {value}`)
			elseif value then
				succeeded()
			end
			start.waiting -= 1
			if start.waiting == 0 and self._starting == start and self.session == session then
				finish(self, session, start)
			end
		end)
	end
	for _, player in members do
		run(function()
			return session:addPlayer(player)
		end, function()
			start.admitted += 1
		end)
	end
	run(function()
		return deps.populate(session)
	end, function()
		start.populated = true
	end)
	return true
end

function RunLifecycle.start(self: RunLifecycle): boolean
	assert(not self.session, "already started")
	return launch(self)
end

local function hasFinished(session: Session, player: any): boolean
	local phase = session:phaseOf(player)
	return phase == "Failed" or phase == "Completed"
end

function RunLifecycle.state(self: RunLifecycle): State
	local session = self.session
	if self._closed then
		return "Closed"
	elseif self._starting then
		return "Starting"
	elseif not session or #self._members == 0 then
		return "Idle"
	end
	for _, player in self._members do
		if not hasFinished(session, player) then
			return "Active"
		end
	end
	return "Over"
end

-- Safe to call twice for one player. Somebody who arrives after the run has ended, or
-- finds an empty server with a used one, starts a new run.
function RunLifecycle.addPlayer(self: RunLifecycle, player: any)
	local session = self.session
	if self._closed or table.find(self._members, player) then
		return
	end
	local over = self:state() == "Over" or (#self._members == 0 and session ~= nil and session:isSpent())
	table.insert(self._members, player)
	if not session or over then
		launch(self)
		return
	end
	self._deps.spawn(function()
		session:addPlayer(player)
	end)
end

function RunLifecycle.removePlayer(self: RunLifecycle, player: any)
	local index = table.find(self._members, player)
	if index then
		table.remove(self._members, index)
	end
	self._requestedAt[player] = nil
	if self.session then
		self.session:removePlayer(player)
	end
end

local function refusal(self: RunLifecycle, session: Session, player: any, payload: any): string?
	if type(payload) ~= "table" or type(payload.sessionId) ~= "string" then
		return "InvalidRequest"
	elseif payload.sessionId ~= session.id then
		return "SessionMismatch" -- a repeat of the request that already restarted it
	elseif self._starting then
		return "RestartInProgress"
	elseif not hasFinished(session, player) then
		return "NotFinished"
	elseif self._members[1] ~= player then
		return "NotOwner"
	elseif self:state() ~= "Over" then
		return "OthersActive"
	end
	return nil
end

-- One player's restart request. Returns the refusal code, or nil if a new run began.
function RunLifecycle.request(self: RunLifecycle, player: any, payload: any): string?
	local session, now = self.session, self._deps.now()
	if self._closed or not session or not table.find(self._members, player) then
		return "SessionClosed"
	end
	local last = self._requestedAt[player]
	if last and now - last < self._deps.settings.restartInterval then
		return "RateLimited" -- no reply, so spam is not amplified
	end
	self._requestedAt[player] = now

	local code = refusal(self, session, player, payload)
	if not code then
		if launch(self) then
			self.restarts += 1
			return nil
		end
		code = "RestartFailed"
	end
	session:tell(player, { type = "RestartRejected", code = code })
	return code
end

-- Gives up on a start that hangs, so the player can try again. Call every second or so.
function RunLifecycle.update(self: RunLifecycle)
	local start, session = self._starting, self.session
	if start and session and self._deps.now() - start.at > self._deps.settings.startTimeout then
		self._deps.log(`session {session.id} took too long to start`)
		self._starting = nil
		session:abort("StartFailed")
	end
end

function RunLifecycle.close(self: RunLifecycle)
	if self._closed then
		return
	end
	self._closed = true
	self._starting = nil
	if self.session then
		closeSession(self, self.session)
	end
end

return RunLifecycle
