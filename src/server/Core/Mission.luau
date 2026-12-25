--!strict
--[[
	The objective of one run: survive for a fixed time, or defeat every infected. Pure
	logic, owned by one session, so a restart starts from a new one.

	Order of events. Deaths, rescues and expired rescues are settled first; only then does
	the mission look at the clock. While any player is dying, being rescued or without a
	recovered host, nothing is awarded, even if the time is already up. A rescue therefore
	has to succeed before the mission can be completed, and a failed one fails it.

	A result is reached once. Afterwards the clock stands still and nothing changes it.
]]

export type State = "Waiting" | "Running" | "Completed" | "Failed"

export type Standing = {
	active: number, -- in control of a living host
	unresolved: number, -- dying, in a rescue, or recovering a host
	loading: number, -- not in a host yet
	failed: number,
}

export type Infected = { total: number, left: number }

export type Dependencies = {
	duration: number, -- seconds
	now: () -> number,
	standing: () -> Standing,
	infected: () -> Infected,
	ended: (state: State, cause: string) -> (),
}

-- What clients may show. Seconds, so no clocks need to agree.
export type Summary = {
	state: State,
	duration: number,
	remaining: number,
	infectedLeft: number,
}

local Mission = {}
Mission.__index = Mission

type Fields = {
	state: State,
	_deps: Dependencies,
	_startedAt: number,
	_endedAt: number?,
}
export type Mission = typeof(setmetatable({} :: Fields, Mission))

function Mission.new(deps: Dependencies): Mission
	return setmetatable(
		{ state = "Waiting" :: State, _deps = deps, _startedAt = 0, _endedAt = nil } :: Fields,
		Mission
	)
end

-- Starts the clock. False if it has started before.
function Mission.start(self: Mission): boolean
	if self.state ~= "Waiting" then
		return false
	end
	self.state = "Running"
	self._startedAt = self._deps.now()
	return true
end

function Mission.elapsed(self: Mission): number
	if self.state == "Waiting" then
		return 0
	end
	return math.max(0, (self._endedAt or self._deps.now()) - self._startedAt)
end

function Mission.isOver(self: Mission): boolean
	return self.state == "Completed" or self.state == "Failed"
end

local function finish(self: Mission, state: State, cause: string)
	self.state = state
	self._endedAt = self._deps.now()
	self._deps.ended(state, cause)
end

-- Call right after deaths and rescues have been settled.
function Mission.update(self: Mission)
	if self.state ~= "Running" then
		return
	end
	local standing = self._deps.standing()
	if standing.unresolved > 0 then
		return
	elseif standing.active == 0 then
		if standing.failed > 0 and standing.loading == 0 then
			finish(self, "Failed", "NobodyLeft")
		end
		return
	end
	local infected = self._deps.infected()
	if infected.total > 0 and infected.left == 0 then
		finish(self, "Completed", "AllDefeated")
	elseif self:elapsed() >= self._deps.duration then
		finish(self, "Completed", "Survived")
	end
end

function Mission.summary(self: Mission): Summary
	local infected = self._deps.infected()
	return {
		state = self.state,
		duration = self._deps.duration,
		remaining = math.max(0, self._deps.duration - self:elapsed()),
		infectedLeft = infected.left,
	}
end

-- Studio tools only: back to before the start, or forward to its last seconds.
function Mission.reset(self: Mission)
	if not self:isOver() then
		self.state = "Waiting"
	end
end

function Mission.skipTo(self: Mission, remaining: number)
	if self.state == "Running" then
		self._startedAt = self._deps.now() - math.max(0, self._deps.duration - remaining)
	end
end

return Mission
