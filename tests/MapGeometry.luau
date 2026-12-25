--[[
	Reads the authored map and answers simple questions about its solids: how high the
	floor is, whether a body fits, whether a ray is blocked and which spots connect.

	This is arithmetic on boxes. It is not Roblox pathfinding, physics or a Humanoid, and a
	route found here is only a route the geometry does not rule out.
]]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3

local MapGeometry = {}

export type Solid = {
	name: string,
	path: string,
	node: any,
	size: any,
	frame: any,
	wedge: boolean,
	low: any,
	high: any,
}

local function boundsOf(frame: any, size: any): (any, any)
	local x, y, z, a, b, c, d, e, f, g, h, i = frame:GetComponents()
	local half = size / 2
	local reach = Vector3.new(
		math.abs(a) * half.X + math.abs(b) * half.Y + math.abs(c) * half.Z,
		math.abs(d) * half.X + math.abs(e) * half.Y + math.abs(f) * half.Z,
		math.abs(g) * half.X + math.abs(h) * half.Y + math.abs(i) * half.Z
	)
	local centre = Vector3.new(x, y, z)
	return centre - reach, centre + reach
end

function MapGeometry.load(path: string): any
	local root = serde.decode("json", fs.readFile(path))
	local map: any = { root = root, parts = {}, solids = {}, byPath = {} }
	local function visit(node: any, trail: string)
		local properties = node.properties or {}
		local here = if trail == "" then node.name or "Map" else `{trail}/{node.name}`
		map.byPath[here] = map.byPath[here] or node
		if node.className == "Part" or node.className == "WedgePart" then
			local frame = roblox.CFrame.new(table.unpack(properties.CFrame))
			local size = Vector3.new(table.unpack(properties.Size))
			local low, high = boundsOf(frame, size)
			local solid = {
				name = node.name,
				path = here,
				node = node,
				size = size,
				frame = frame,
				wedge = node.className == "WedgePart",
				low = low,
				high = high,
				collides = properties.CanCollide ~= false,
				query = properties.CanQuery ~= false,
				-- The world-to-local rows, kept as numbers because this is the hot path.
				axes = { frame.RightVector, frame.UpVector, -frame.LookVector },
				at = frame.Position,
			}
			table.insert(map.parts, solid)
			if solid.collides then
				table.insert(map.solids, solid)
			end
		end
		for _, child in node.children or {} do
			visit(child, here)
		end
	end
	visit(root, "")
	return map
end

-- Where a line enters and leaves a solid, as fractions of the line, or nil.
local function clip(solid: any, from: any, delta: any, low: number, high: number): (number?, number?)
	local offset = from - solid.at
	local size = solid.size
	local halves = { size.X / 2, size.Y / 2, size.Z / 2 }
	local starts, steps = {}, {}
	for index = 1, 3 do
		local axis = solid.axes[index]
		local start, step = offset:Dot(axis), delta:Dot(axis)
		starts[index], steps[index] = start, step
		local half = halves[index]
		if math.abs(step) < 1e-9 then
			if math.abs(start) > half then
				return nil, nil
			end
		else
			local a, b = (-half - start) / step, (half - start) / step
			low, high = math.max(low, math.min(a, b)), math.min(high, math.max(a, b))
			if low > high then
				return nil, nil
			end
		end
	end
	if solid.wedge then
		-- Keep the half below the slope, which rises toward local +Z.
		local start = starts[2] / size.Y - starts[3] / size.Z
		local step = steps[2] / size.Y - steps[3] / size.Z
		if math.abs(step) < 1e-9 then
			if start > 0 then
				return nil, nil
			end
		elseif step > 0 then
			high = math.min(high, -start / step)
		else
			low = math.max(low, -start / step)
		end
		if low > high then
			return nil, nil
		end
	end
	return low, high
end

-- What a ray meets first, using the same flags the game's rays use.
function MapGeometry.ray(map: any, from: any, to: any, respectCollide: boolean?): any
	local delta = to - from
	local best, nearest = nil, 1
	for _, solid in map.parts do
		if if respectCollide then solid.collides else solid.query then
			local enter = clip(solid, from, delta, 0, nearest)
			if enter and enter < nearest then
				best, nearest = solid, enter
			end
		end
	end
	return best
end

-- Walking grid ---------------------------------------------------------------------------

local CELL = 1
local RADIUS = 1.75
local STEP = 1.6 -- ledges up to this are walked over
local HEIGHT = 5.2
local CLIMB = 1.2 -- between neighbouring cells
local UP, HEAVEN = Vector3.new(0, 100, 0), 60
local RING = {}
for index = 0, 7 do
	local angle = index * math.pi / 4
	table.insert(RING, { math.cos(angle) * RADIUS, math.sin(angle) * RADIUS })
end

function MapGeometry.grid(map: any, bounds: any): any
	local grid: any = { bounds = bounds, cells = {}, width = (bounds.maxX - bounds.minX) // CELL }
	local solids = map.solids
	local buckets: { [number]: { any } } = {}
	local span = 4
	local function bucketOf(x: number, z: number): number
		return math.floor(x / span) * 4096 + math.floor(z / span)
	end
	for _, solid in solids do
		for bx = math.floor((solid.low.X - RADIUS) / span), math.floor((solid.high.X + RADIUS) / span) do
			for bz = math.floor((solid.low.Z - RADIUS) / span), math.floor((solid.high.Z + RADIUS) / span) do
				local key = bx * 4096 + bz
				buckets[key] = buckets[key] or {}
				table.insert(buckets[key], solid)
			end
		end
	end
	local function column(x: number, z: number, near: { any }): { { number } }
		local spans = {}
		local base = Vector3.new(x, HEAVEN - 100, z)
		for _, solid in near do
			if x >= solid.low.X and x <= solid.high.X and z >= solid.low.Z and z <= solid.high.Z then
				local enter, exit = clip(solid, base, UP, 0, 1)
				if enter and exit then
					table.insert(spans, { HEAVEN - 100 + enter * 100, HEAVEN - 100 + exit * 100 })
				end
			end
		end
		return spans
	end
	for ix = 0, (bounds.maxX - bounds.minX) // CELL - 1 do
		for iz = 0, (bounds.maxZ - bounds.minZ) // CELL - 1 do
			local x, z = bounds.minX + (ix + 0.5) * CELL, bounds.minZ + (iz + 0.5) * CELL
			local near = buckets[bucketOf(x, z)]
			if not near then
				continue
			end
			local centre = column(x, z, near)
			local rings = nil
			for _, floor in centre do
				local y = floor[2]
				local function free(spans: { { number } }): boolean
					for _, s in spans do
						if s[1] < y + HEIGHT and s[2] > y + STEP then
							return false
						end
					end
					return true
				end
				if y > -0.5 and y < 45 and free(centre) then
					if not rings then
						rings = {}
						for _, offset in RING do
							table.insert(rings, column(x + offset[1], z + offset[2], near))
						end
					end
					local fits = true
					for _, spans in rings do
						fits = fits and free(spans)
					end
					if fits then
						local key = ix * 1024 + iz
						grid.cells[key] = grid.cells[key] or {}
						table.insert(grid.cells[key], { y = y, x = x, z = z, key = key, reached = false })
					end
				end
			end
		end
	end
	return grid
end

function MapGeometry.spot(grid: any, x: number, y: number, z: number): any
	local best, distance = nil, 1.3
	for dx = -1, 1 do
		for dz = -1, 1 do
			local ix = math.floor((x - grid.bounds.minX) / CELL) + dx
			local iz = math.floor((z - grid.bounds.minZ) / CELL) + dz
			for _, cell in grid.cells[ix * 1024 + iz] or {} do
				local off = math.abs(cell.y - y) + (math.abs(dx) + math.abs(dz)) * 0.1
				if off < distance then
					best, distance = cell, off
				end
			end
		end
	end
	return best
end

-- Marks every cell connected to the start, and returns them. closed holds { low, high }
-- boxes nobody may enter, to test what else leads somewhere.
function MapGeometry.flood(grid: any, start: any, closed: { any }?): { any }
	local function open(cell: any): boolean
		for _, box in closed or {} do
			local low, high = box[1], box[2]
			if
				cell.x > low.X
				and cell.x < high.X
				and cell.z > low.Z
				and cell.z < high.Z
				and cell.y + HEIGHT > low.Y
				and cell.y < high.Y
			then
				return false
			end
		end
		return true
	end
	for _, column in grid.cells do
		for _, cell in column do
			cell.reached = false
		end
	end
	start.reached = true
	local queue, head = { start }, 1
	while queue[head] do
		local cell = queue[head]
		head += 1
		for _, step in { 1024, -1024, 1, -1 } do
			for _, other in grid.cells[cell.key + step] or {} do
				if not other.reached and math.abs(other.y - cell.y) <= CLIMB and open(other) then
					other.reached = true
					table.insert(queue, other)
				end
			end
		end
	end
	return queue
end

return MapGeometry
