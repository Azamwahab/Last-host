--!strict
--[[
	Every infected of one run, whether or not it has a rig. Pure logic, owned by one
	session, so a restart starts from the map's markers again.

	A record is the infected: it keeps its id, look, health, place and damage credit while
	rigs come and go. Only the nearest records hold a rig, up to a limit. Migration may
	move a record that has none. A dead record is
	never used again and nothing replaces it. A record without a rig is not in the world:
	it cannot be seen, hit or counted as defeated.
]]

local Vec = require("./AI/Vec")

export type Tier = "Dormant" | "Starting" | "Active" | "Dead"

export type Spawn = { position: Vec.Vec, facing: number, appearanceId: string, group: string }

export type Record = {
	id: string,
	appearanceId: string,
	group: string,
	position: Vec.Vec,
	facing: number,
	health: number?, -- nil until it has had a rig: full health
	tier: Tier,
	bodyId: string?,
	since: number, -- when it last got a rig
	retryAt: number,
	failures: number,
	approaching: boolean, -- on its way to a disturbance, see Migration
	credit: any, -- damage players have dealt, carried from rig to rig
}

export type Settings = {
	activateDistance: number,
	deactivateDistance: number,
	swapMargin: number,
	minActiveSeconds: number,
	maxActivationsPerUpdate: number,
	maxDeactivationsPerUpdate: number,
	retrySeconds: number,
	approachBonus: number, -- studs of advantage for an infected on its way to a fight
}

export type Dependencies = {
	sessionId: string,
	settings: Settings,
	maxRigs: () -> number,
	now: () -> number,
	focus: () -> { Vec.Vec }, -- players, recent gunfire and humans under attack
	isVisible: (point: Vec.Vec) -> boolean, -- to a player
	isClear: (point: Vec.Vec) -> boolean, -- nobody stands there
	isBusy: (bodyId: string) -> boolean, -- fighting, or hurt a moment ago
	read: (bodyId: string) -> { position: Vec.Vec, facing: number, health: number }?,
	-- Starts making a rig, and later calls `created` once, with nil if it failed.
	create: (record: Record) -> (),
	release: (record: Record) -> (), -- removes the rig, after `credit` has been saved
	log: (string) -> (),
}

local Population = {}
Population.__index = Population

type Fields = { _deps: Dependencies, _records: { Record }, _closed: boolean }
export type Population = typeof(setmetatable({} :: Fields, Population))

function Population.new(deps: Dependencies, spawns: { Spawn }): Population
	local records: { Record } = {}
	for index, spawn in spawns do
		local record: Record = {
			id = `{deps.sessionId}:Z{index}`,
			appearanceId = spawn.appearanceId,
			group = spawn.group,
			position = spawn.position,
			facing = spawn.facing,
			health = nil,
			tier = "Dormant",
			bodyId = nil,
			since = 0,
			retryAt = 0,
			failures = 0,
			approaching = false,
			credit = nil,
		}
		table.insert(records, record)
	end
	return setmetatable({ _deps = deps, _records = records, _closed = false } :: Fields, Population)
end

local function distanceTo(point: Vec.Vec, focus: { Vec.Vec }): number
	local nearest = math.huge
	for _, at in focus do
		nearest = math.min(nearest, Vec.distance(point, at))
	end
	return nearest
end

-- Copies the live state back into the records. Returns how many hold a rig.
local function refresh(self: Population): number
	local rigs = 0
	for _, record in self._records do
		if record.tier == "Active" then
			local bodyId = record.bodyId
			local state = if bodyId then self._deps.read(bodyId) else nil
			if not state or state.health <= 0 then
				-- Killed, or its rig left the world. Either way it is gone for this run.
				record.tier, record.health, record.bodyId = "Dead", 0, nil
			else
				record.position, record.facing, record.health = state.position, state.facing, state.health
			end
		end
		if record.tier == "Active" or record.tier == "Starting" then
			rigs += 1
		end
	end
	return rigs
end

type Ranked = { record: Record, distance: number }

local function ranked(self: Population, tier: Tier, focus: { Vec.Vec }): { Ranked }
	local list: { Ranked } = {}
	for _, record in self._records do
		if record.tier == tier then
			local distance = distanceTo(record.position, focus)
			if record.approaching then
				distance -= self._deps.settings.approachBonus
			end
			table.insert(list, { record = record, distance = distance })
		end
	end
	table.sort(list, function(a: Ranked, b: Ranked)
		return if a.distance == b.distance then a.record.id < b.record.id else a.distance < b.distance
	end)
	return list
end

-- Farthest first. An infected in view, in a fight, or only just placed keeps its rig.
local function releaseSome(
	self: Population,
	focus: { Vec.Vec },
	full: boolean,
	nearestWaiting: number
): number
	local deps, settings, now = self._deps, self._deps.settings, self._deps.now()
	local active = ranked(self, "Active", focus)
	local released = 0
	for index = #active, 1, -1 do
		local record, distance = active[index].record, active[index].distance
		local wanted = full and nearestWaiting <= settings.activateDistance
		local outranked = wanted and distance > nearestWaiting + settings.swapMargin
		if
			released >= settings.maxDeactivationsPerUpdate
			or not (distance > settings.deactivateDistance or outranked)
		then
			break -- everyone left is nearer
		end
		if
			now - record.since >= settings.minActiveSeconds
			and record.bodyId
			and not deps.isBusy(record.bodyId)
			and not deps.isVisible(record.position)
		then
			deps.release(record)
			record.tier, record.bodyId = "Dormant", nil
			released += 1
		end
	end
	return released
end

--[[
	Call every settings.updateInterval. While loading, before a player can look around,
	rigs may also appear in view and none are taken away. Returns how many rigs were
	started.
]]
function Population.update(self: Population, loading: boolean?): number
	if self._closed then
		return 0
	end
	local deps, settings, now = self._deps, self._deps.settings, self._deps.now()
	local rigs = refresh(self)
	local focus = deps.focus()
	local waiting = ranked(self, "Dormant", focus)
	local limit = deps.maxRigs()
	if not loading then
		rigs -= releaseSome(self, focus, rigs >= limit, if waiting[1] then waiting[1].distance else math.huge)
	end
	local started = 0
	for _, entry in waiting do
		local record = entry.record
		if
			rigs >= limit
			or started >= settings.maxActivationsPerUpdate
			or entry.distance > settings.activateDistance
		then
			break
		end
		if
			now >= record.retryAt
			and (loading or (deps.isClear(record.position) and not deps.isVisible(record.position)))
		then
			record.tier = "Starting"
			rigs += 1
			started += 1
			deps.create(record)
		end
	end
	return started
end

-- The answer to `create`. False if nobody is waiting for this rig any more.
function Population.created(self: Population, record: Record, bodyId: string?): boolean
	if self._closed or record.tier ~= "Starting" then
		return false
	end
	if not bodyId then
		record.failures += 1
		record.tier = "Dormant"
		record.retryAt = self._deps.now() + self._deps.settings.retrySeconds * record.failures
		self._deps.log(`no rig for {record.id}, attempt {record.failures}`)
		return false
	end
	record.tier, record.bodyId, record.since = "Active", bodyId, self._deps.now()
	record.failures = 0
	return true
end

function Population.isStarting(self: Population): boolean
	for _, record in self._records do
		if record.tier == "Starting" then
			return true
		end
	end
	return false
end

function Population.records(self: Population): { Record }
	return self._records
end

export type Counts = { total: number, dormant: number, starting: number, active: number, dead: number }

function Population.counts(self: Population): Counts
	local counts: Counts = { total = #self._records, dormant = 0, starting = 0, active = 0, dead = 0 }
	for _, record in self._records do
		if record.tier == "Dormant" then
			counts.dormant += 1
		elseif record.tier == "Starting" then
			counts.starting += 1
		elseif record.tier == "Active" then
			counts.active += 1
		else
			counts.dead += 1
		end
	end
	return counts
end

-- The session ended. Rigs still being made will find nobody waiting for them.
function Population.close(self: Population)
	self._closed = true
end

return Population
