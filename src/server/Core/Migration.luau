--!strict
--[[
	Draws infected that have no rig toward gunfire, so a distant crowd arrives instead of
	waiting where the map placed it. Pure logic, owned by one session.

	A record without a rig only ever changes its place and its facing here: it cannot see,
	hit, or be hit, and keeps its id, look, health and credit. It moves along authored
	street segments. It reaches the first one only if a body could walk there in a straight
	line on its own level, so one that is indoors or on an upper floor stays where it is
	until it gets a rig and real navigation. It never moves into view of a player.
]]

local Population = require("./Population")
local Streets = require("./Streets")
local Vec = require("./AI/Vec")

export type Settings = {
	speed: number, -- studs per second
	hearingDistance: number,
	attentionSeconds: number, -- how long one disturbance keeps drawing them
	joinDistance: number, -- to the nearest street segment's end
	joinLevel: number, -- studs of height difference allowed for that
	joinRetry: number, -- seconds before trying again
	joinChecks: number, -- walk checks per update, for everyone together
	standoff: number, -- never nearer to a player than this
	spacing: number, -- behind another one on the same way
	maxMoves: number, -- records moved per update
}

export type Dependencies = {
	settings: Settings,
	streets: Streets.Streets,
	now: () -> number,
	disturbances: () -> { Vec.Vec },
	players: () -> { Vec.Vec },
	isVisible: (point: Vec.Vec) -> boolean, -- to a player
	canWalk: (from: Vec.Vec, to: Vec.Vec) -> boolean, -- in a straight line, on one level
}

type Travel = {
	node: number?, -- the node it is walking to, or standing at
	goal: number?,
	retryAt: number,
}
type Interest = { position: Vec.Vec, node: number, at: number }

local MAX_INTERESTS = 6
local SAME_PLACE = 24 -- studs; a moving fight is one disturbance

local Migration = {}
Migration.__index = Migration

type Fields = {
	_deps: Dependencies,
	_travels: { [string]: Travel },
	_interests: { Interest },
	_turn: number, -- whose turn it is, when not everyone can move in one update
	_lastAt: number?,
}
export type Migration = typeof(setmetatable({} :: Fields, Migration))

function Migration.new(deps: Dependencies): Migration
	return setmetatable(
		{ _deps = deps, _travels = {}, _interests = {}, _turn = 0, _lastAt = nil } :: Fields,
		Migration
	)
end

-- The node closest to a place, which may itself be indoors or on a roof.
local function nodeNear(self: Migration, point: Vec.Vec): number?
	return self._deps.streets:near(point, math.huge, math.huge)[1]
end

local function listen(self: Migration, now: number)
	local settings = self._deps.settings
	for _, position in self._deps.disturbances() do
		local known: Interest? = nil
		for _, interest in self._interests do
			if Vec.distance(interest.position, position) <= SAME_PLACE then
				known = interest
				break
			end
		end
		local node = nodeNear(self, position)
		if known and node then
			known.position, known.node, known.at = position, node, now
		elseif node then
			table.insert(self._interests, { position = position, node = node, at = now })
		end
	end
	for index = #self._interests, 1, -1 do
		if now - self._interests[index].at > settings.attentionSeconds then
			table.remove(self._interests, index)
		end
	end
	while #self._interests > MAX_INTERESTS do
		table.remove(self._interests, 1)
	end
end

local function interestFor(self: Migration, position: Vec.Vec): Interest?
	local best: Interest?, nearest = nil, self._deps.settings.hearingDistance
	for _, interest in self._interests do
		local distance = Vec.distance(position, interest.position)
		if distance <= nearest then
			best, nearest = interest, distance
		end
	end
	return best
end

-- Whether somebody on the same way stands right in front of this place.
local function isQueued(
	self: Migration,
	records: { Population.Record },
	record: Population.Record,
	place: Vec.Vec,
	goal: number
): boolean
	local streets, spacing = self._deps.streets, self._deps.settings.spacing
	local target = streets:position(goal)
	local mine = Vec.flat(record.position, target)
	for _, other in records do
		if
			other ~= record
			and other.tier ~= "Dead"
			and Vec.distance(place, other.position) < spacing
			and Vec.distance(place, other.position) < Vec.distance(record.position, other.position)
		then
			local travel = self._travels[other.id]
			local sameWay = other.tier ~= "Dormant" or (travel ~= nil and travel.goal == goal)
			local theirs = Vec.flat(other.position, target)
			if sameWay and (theirs < mine or (theirs == mine and other.id < record.id)) then
				return true
			end
		end
	end
	return false
end

local function mayStand(self: Migration, from: Vec.Vec, place: Vec.Vec, players: { Vec.Vec }): boolean
	for _, player in players do
		local distance = Vec.distance(place, player)
		if distance < self._deps.settings.standoff and distance < Vec.distance(from, player) then
			return false
		end
	end
	return not self._deps.isVisible(place)
end

-- Finds the first node to walk to. Uses up `checks`. Returns how many are left.
local function join(
	self: Migration,
	record: Population.Record,
	travel: Travel,
	checks: number,
	now: number
): number
	local settings, streets = self._deps.settings, self._deps.streets
	for index, node in streets:near(record.position, settings.joinDistance, settings.joinLevel) do
		if index > 3 then
			break
		elseif checks <= 0 then
			return 0 -- another time
		end
		checks -= 1
		if self._deps.canWalk(record.position, streets:position(node)) then
			travel.node = node
			return checks
		end
	end
	travel.retryAt = now + settings.joinRetry
	return checks
end

--[[
	Call right before Population.update. Returns how many records moved. Marks them as
	`approaching`, which puts them ahead of others when rigs are handed out.
]]
function Migration.update(self: Migration, records: { Population.Record }): number
	local settings, now = self._deps.settings, self._deps.now()
	local passed = math.clamp(now - (self._lastAt or now), 0, 1)
	self._lastAt = now
	listen(self, now)
	for _, record in records do
		record.approaching = false
		if record.tier ~= "Dormant" then
			self._travels[record.id] = nil -- it may have walked anywhere since
		end
	end
	if #self._interests == 0 or passed == 0 then
		return 0
	end

	local streets, players = self._deps.streets, self._deps.players()
	local moved, checks, count = 0, settings.joinChecks, #records
	for offset = 1, count do
		if moved >= settings.maxMoves then
			self._turn = (self._turn + offset - 1) % count
			break
		end
		local record = records[(self._turn + offset - 1) % count + 1]
		local interest = if record.tier == "Dormant" then interestFor(self, record.position) else nil
		if not interest then
			continue
		end
		local travel: Travel = self._travels[record.id] or { node = nil, goal = nil, retryAt = 0 }
		self._travels[record.id] = travel
		if not travel.node and now >= travel.retryAt then
			checks = join(self, record, travel, checks, now)
		end
		local node = travel.node
		if not node then
			continue
		end
		travel.goal = interest.node
		local target = streets:position(node)
		if Vec.distance(record.position, target) < 0.01 then
			local onward = streets:step(node, interest.node)
			if not onward then
				continue -- arrived, or no way there
			end
			travel.node, node = onward, onward
			target = streets:position(onward)
		end
		local length = Vec.distance(record.position, target)
		local share = math.min(1, settings.speed * passed / length)
		local from = record.position
		local place = if share == 1
			then target
			else Vec.add(
				from,
				Vec.scale(Vec.new(target.x - from.x, target.y - from.y, target.z - from.z), share)
			)
		if
			isQueued(self, records, record, place, interest.node) or not mayStand(self, from, place, players)
		then
			continue
		end
		record.facing = math.deg(math.atan2(from.x - target.x, from.z - target.z))
		record.position = place
		record.approaching = true
		moved += 1
	end
	return moved
end

return Migration
