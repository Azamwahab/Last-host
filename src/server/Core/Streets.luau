--!strict
--[[
	Authored street segments, as a graph. Pure logic, shared by everyone who travels on it.
	One search from a destination answers the way there from every place, and is kept, so a
	hundred travellers to the same noise cost one search.
]]

local Vec = require("./AI/Vec")

export type Node = { name: string, position: Vec.Vec, links: { string } }

type Found = { index: number, distance: number }
type Way = { next: { number }, distance: { number } }

local Streets = {}
Streets.__index = Streets

type Fields = { _nodes: { Node }, _links: { { number } }, _ways: { [number]: Way } }
export type Streets = typeof(setmetatable({} :: Fields, Streets))

-- A link listed at one end counts for both. Fails loudly on a link to nowhere.
function Streets.new(nodes: { Node }): Streets
	local indexOf: { [string]: number } = {}
	for index, node in nodes do
		assert(not indexOf[node.name], `[LastHost] two route nodes are called {node.name}`)
		indexOf[node.name] = index
	end
	local links: { { number } } = {}
	for index in nodes do
		links[index] = {}
	end
	for index, node in nodes do
		for _, name in node.links do
			local other = assert(indexOf[name], `[LastHost] route node {node.name} links to unknown {name}`)
			assert(other ~= index, `[LastHost] route node {name} links to itself`)
			if not table.find(links[index], other) then
				table.insert(links[index], other)
				table.insert(links[other], index)
			end
		end
	end
	return setmetatable({ _nodes = nodes, _links = links, _ways = {} } :: Fields, Streets)
end

function Streets.position(self: Streets, index: number): Vec.Vec
	return self._nodes[index].position
end

function Streets.links(self: Streets, index: number): { number }
	return self._links[index]
end

function Streets.count(self: Streets): number
	return #self._nodes
end

-- The nodes within range of a point and on its level, nearest first.
function Streets.near(self: Streets, point: Vec.Vec, range: number, level: number): { number }
	local found: { Found } = {}
	for index, node in self._nodes do
		local distance = Vec.flat(point, node.position)
		if distance <= range and math.abs(node.position.y - point.y) <= level then
			table.insert(found, { index = index, distance = distance })
		end
	end
	table.sort(found, function(a: Found, b: Found)
		return if a.distance == b.distance then a.index < b.index else a.distance < b.distance
	end)
	local list: { number } = {}
	for _, entry in found do
		table.insert(list, entry.index)
	end
	return list
end

-- The way to `goal` from every node, by length.
local function wayTo(self: Streets, goal: number): Way
	local known = self._ways[goal]
	if known then
		return known
	end
	local distance: { number }, next: { number }, done: { [number]: boolean } = {}, {}, {}
	for index in self._nodes do
		distance[index], next[index] = math.huge, 0
	end
	distance[goal] = 0
	for _ = 1, #self._nodes do
		local current, best = 0, math.huge
		for index in self._nodes do
			if not done[index] and distance[index] < best then
				current, best = index, distance[index]
			end
		end
		if current == 0 then
			break -- the rest is not connected
		end
		done[current] = true
		for _, other in self._links[current] do
			local length = best + Vec.distance(self._nodes[current].position, self._nodes[other].position)
			if length < distance[other] then
				distance[other], next[other] = length, current
			end
		end
	end
	local way = { next = next, distance = distance }
	self._ways[goal] = way
	return way
end

-- The next node from `from` toward `goal`, or nil at the goal or without a way.
function Streets.step(self: Streets, from: number, goal: number): number?
	local next = wayTo(self, goal).next[from]
	return if next == 0 then nil else next
end

function Streets.distance(self: Streets, from: number, goal: number): number
	return wayTo(self, goal).distance[from]
end

return Streets
