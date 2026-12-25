--!strict
--[[
	What each player achieved in the current run. Pure logic, owned by one session, so a
	restart starts from nothing. Figures are frozen the first time they are settled.

	An infected counts only if the player earned it from a body they were controlling:
	they landed the kill, or dealt enough of its health earlier. AI kills never count.
]]

local HostRegistry = require("./HostRegistry")

export type Summary = { survivedSeconds: number, possessions: number, infectedDefeated: number }

export type Dependencies = {
	registry: HostRegistry.HostRegistry,
	factionOf: (classId: string) -> string?,
	contributionShare: number,
	now: () -> number,
}

export type Damage = { attackerId: string, targetId: string, applied: number, killed: boolean }

type Record = { startedAt: number?, possessions: number, infectedDefeated: number, settled: Summary? }

local RunStats = {}
RunStats.__index = RunStats

type Fields = {
	_deps: Dependencies,
	_records: { [string]: Record },
	-- Target body -> consciousness -> health removed while in direct control.
	_dealt: { [string]: { [string]: number } },
}
export type RunStats = typeof(setmetatable({} :: Fields, RunStats))

function RunStats.new(deps: Dependencies): RunStats
	return setmetatable({ _deps = deps, _records = {}, _dealt = {} } :: Fields, RunStats)
end

local function recordOf(self: RunStats, consciousnessId: string): Record
	local existing = self._records[consciousnessId]
	if existing then
		return existing
	end
	local record: Record = { startedAt = nil, possessions = 0, infectedDefeated = 0, settled = nil }
	self._records[consciousnessId] = record
	return record
end

-- First control of a body starts the clock; later calls change nothing.
function RunStats.started(self: RunStats, consciousnessId: string)
	local record = recordOf(self, consciousnessId)
	record.startedAt = record.startedAt or self._deps.now()
end

function RunStats.possessed(self: RunStats, consciousnessId: string)
	local record = recordOf(self, consciousnessId)
	if not record.settled then
		record.possessions += 1
	end
end

-- Call for every applied damage report, while the attacker's controller is still current.
function RunStats.damaged(self: RunStats, report: Damage)
	local registry = self._deps.registry
	local target, attacker = registry:get(report.targetId), registry:get(report.attackerId)
	if not target or self._deps.factionOf(target.classId) ~= "Infected" then
		return
	end
	local finisher: string? = nil
	if attacker and attacker.controller.kind == "Player" then
		local id = attacker.controller.consciousnessId
		local dealt = self._dealt[target.id] or {}
		self._dealt[target.id] = dealt
		dealt[id] = (dealt[id] or 0) + report.applied
		finisher = id
	end
	if not report.killed then
		return
	end
	local needed = target.state.maxHealth * self._deps.contributionShare
	for consciousnessId, amount in self._dealt[target.id] or {} do
		local record = recordOf(self, consciousnessId)
		if not record.settled and (consciousnessId == finisher or amount >= needed) then
			record.infectedDefeated += 1
		end
	end
	self._dealt[target.id] = nil
end

-- The body left the session, so damage dealt to it can no longer count.
function RunStats.forgetBody(self: RunStats, bodyId: string)
	self._dealt[bodyId] = nil
end

-- For an infected whose rig is taken away and made again: what players dealt to it moves
-- with it, and is given back under the new body.
function RunStats.takeCredit(self: RunStats, bodyId: string): any
	local dealt = self._dealt[bodyId]
	self._dealt[bodyId] = nil
	return dealt
end

function RunStats.giveCredit(self: RunStats, bodyId: string, credit: any)
	if credit then
		self._dealt[bodyId] = credit
	end
end

function RunStats.forget(self: RunStats, consciousnessId: string)
	self._records[consciousnessId] = nil
	for _, dealt in self._dealt do
		dealt[consciousnessId] = nil
	end
end

-- Closes the record. Every later call returns the same figures.
function RunStats.settle(self: RunStats, consciousnessId: string): Summary
	local record = recordOf(self, consciousnessId)
	local existing = record.settled
	if existing then
		return existing
	end
	local settled: Summary = {
		survivedSeconds = if record.startedAt then math.max(0, self._deps.now() - record.startedAt) else 0,
		possessions = record.possessions,
		infectedDefeated = record.infectedDefeated,
	}
	record.settled = settled
	return settled
end

return RunStats
