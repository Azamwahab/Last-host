--[[
	Checks the authored city as data: what it contains, whether bodies fit, and whether
	routes are open on every floor. This is geometry, not Roblox pathfinding: it cannot
	show that a Humanoid climbs these stairs or that a crowd gets through these doors.
]]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Config = require("../src/shared/Config")
local MapGeometry = require("./MapGeometry")

local Vector3 = roblox.Vector3
local checks = 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end

local map = MapGeometry.load("src/world/UrbanMap.model.json")
local bounds = map.root.attributes

local function childOf(node: any, name: string): any
	for _, item in node.children or {} do
		if item.name == name then
			return item
		end
	end
	error(`{node.name or "map"} has no {name}`)
end
local descriptor = childOf(map.root, "Descriptor")
local function markers(name: string): { any }
	return childOf(descriptor, name).children
end
local function at(node: any): any
	local value = node.properties.CFrame
	return Vector3.new(value[1], value[2], value[3])
end
local ROOT = 3 -- markers stand for the root part, this far above the floor
local spawn = at(childOf(descriptor, "PlayerSpawn"))

-- Contents -------------------------------------------------------------------------------
for _, name in
	{
		"Ground",
		"Markings",
		"Buildings",
		"Boundary",
		"Roadblocks",
		"Backdrop",
		"Vehicles",
		"Street",
		"Story",
	}
do
	expect(#childOf(map.root, name).children > 0, `{name} group`)
end
local buildings = childOf(map.root, "Buildings")
for _, name in { "PoliceStation", "ConvenienceStore", "MarketArcade" } do
	childOf(buildings, name)
end

local survivors, infected = markers("Survivors"), markers("Infected")
expect(#infected >= 40 and #infected <= 60, `{#infected} infected`)
expect(#survivors <= Config.ai.maxHumans - 1, "survivors fit the budget with the player")
local baseline: { [string]: number } = {}
for _, marker in survivors do
	local class = Config.hostClasses[marker.attributes.ClassId]
	expect(class and class.faction == "Human", `{marker.name} class`)
	if marker.attributes.Baseline then
		baseline[marker.attributes.ClassId] = (baseline[marker.attributes.ClassId] or 0) + 1
	end
end
for _, entry in Config.encounter.humans do
	baseline[entry.classId] = (baseline[entry.classId] or 0) - 1
end
for classId, difference in baseline do
	expect(difference == 0, `the four-survivor encounter is kept: {classId}`)
end

local groups: { [string]: number } = {}
for _, marker in infected do
	local group = marker.attributes.Group
	groups[group] = (groups[group] or 0) + 1
	local distance = (at(marker) - spawn).Magnitude
	expect(distance >= Config.urban.minSpawnDistance, `{marker.name} is {distance} studs from the player`)
	local eye, chest = spawn + Vector3.new(0, 1.5, 0), at(marker)
	expect(distance > 90 or MapGeometry.ray(map, eye, chest), `{marker.name} is out of the player's sight`)
end
for _, group in { "MainStreetNorth", "AlleyNorth", "PoliceGround", "PoliceUpper", "PoliceRoof", "Store" } do
	expect(groups[group], `infected in {group}`)
end
for group, count in groups do
	expect(count <= #infected / 4, `{group} does not hold most of them`)
end

-- Parts ----------------------------------------------------------------------------------
local lights, shadowed, lit, transparent, guis, classes = 0, 0, 0, 0, 0, {}
local names: { [string]: boolean } = {}
local function visit(node: any, trail: string)
	classes[node.className] = (classes[node.className] or 0) + 1
	expect(not node.className:find("Script"), `{trail}: no code in the map`)
	if node.className:find("Light$") then
		lights += 1
		lit += if node.properties.Enabled == false then 0 else 1
		shadowed += if node.properties.Shadows and node.properties.Enabled ~= false then 1 else 0
	elseif node.className == "SurfaceGui" then
		guis += 1
	end
	for _, item in node.children or {} do
		visit(item, `{trail}/{item.name}`)
	end
end
visit(map.root, "Map")
for _, part in map.parts do
	local properties = part.node.properties
	expect(properties.Anchored and properties.CanTouch == false, `{part.path} is static`)
	if (properties.Transparency or 0) > 0 and (properties.Transparency or 0) < 1 then
		transparent += 1
	end
	names[part.name] = true
	for _, item in part.node.children or {} do
		if item.className == "PathfindingModifier" then
			expect(not part.collides and not part.query, `{part.path} only informs routes`)
			expect(item.properties.Label == "KeepOff", `{part.path} label`)
		end
	end
end
expect(shadowed <= 6, `{shadowed} lamps cast shadows`)
expect(#map.parts < 4500, `{#map.parts} parts`)

local kitNames: { [string]: boolean } = {}
for _, model in MapGeometry.load("src/world/UrbanKit.model.json").root.children do
	expect(not kitNames[model.name], `{model.name} appears once in the kit`)
	expect(model.attributes and model.attributes.Kind, `{model.name} says what it is`)
	kitNames[model.name] = true
end
local placed: { [string]: number } = {}
local function countKit(node: any)
	local kit = node.attributes and node.attributes.Kit
	if kit then
		expect(kitNames[kit], `{kit} comes from the kit`)
		placed[kit] = (placed[kit] or 0) + 1
	end
	for _, item in node.children or {} do
		countKit(item)
	end
end
countKit(map.root)

-- Routes ---------------------------------------------------------------------------------
-- Wider than the city, to see whether anybody could leave it.
local grid = MapGeometry.grid(map, {
	minX = bounds.minX - 24,
	maxX = bounds.maxX + 24,
	minZ = bounds.minZ - 24,
	maxZ = bounds.maxZ + 24,
})
local start = MapGeometry.spot(grid, spawn.X, spawn.Y - ROOT, spawn.Z)
expect(start, "the player starts on open ground")
local reached = MapGeometry.flood(grid, start)
for _, cell in reached do
	local out = cell.x < bounds.minX - 6
		or cell.x > bounds.maxX + 6
		or cell.z < bounds.minZ - 6
		or cell.z > bounds.maxZ + 6
	assert(not out, `FAILED: the city is open at {cell.x}, {cell.y}, {cell.z}`)
end
checks += 1

for _, folder in { "Survivors", "Infected", "NavPoints", "Entrances" } do
	for _, marker in markers(folder) do
		local position = at(marker)
		local cell = MapGeometry.spot(grid, position.X, position.Y - ROOT, position.Z)
		expect(cell, `a body fits at {marker.name}`)
		expect(cell.reached, `{marker.name} can be walked to`)
	end
end
-- Infected without a rig move only along these segments, so a body must fit all the way.
local routes: { [string]: any } = {}
for _, marker in markers("Routes") do
	routes[marker.name] = marker
end
-- The surface a body stands on, not the ground below a kerb.
local function standing(position: any): any
	for _, height in { 1.1, 0.5, 0 } do
		local cell = MapGeometry.spot(grid, position.X, height, position.Z)
		if cell and cell.reached and cell.y < 1.2 then
			return cell
		end
	end
	return nil
end
local segments, connected, network = 0, {}, {}
for name, marker in routes do
	local from = at(marker)
	local cell = standing(from)
	expect(cell and math.abs(cell.y + ROOT - from.Y) < 0.1, `{name} stands on the street`)
	network[name] = network[name] or {}
	for _, other in (marker.attributes.Links or ""):split(" ") do
		if other == "" then
			continue
		end
		expect(routes[other], `{name} links to {other}`)
		local to = at(routes[other])
		local steps = math.ceil((to - from).Magnitude * 2)
		local y = cell.y
		for index = 0, steps do
			local spot = MapGeometry.spot(
				grid,
				from.X + (to.X - from.X) * index / steps,
				y,
				from.Z + (to.Z - from.Z) * index / steps
			)
			assert(
				spot and spot.reached and math.abs(spot.y - y) <= 1.2,
				`FAILED: {name} to {other} is blocked after {index / 2} studs`
			)
			y = spot.y
		end
		segments += 1
		network[other] = network[other] or {}
		table.insert(network[name], other)
		table.insert(network[other], name)
	end
end
local open: { string }, met = { (next(routes)) :: any }, 0
while #open > 0 do
	local name = table.remove(open) :: string
	if not connected[name] then
		connected[name] = true
		met += 1
		for _, other in network[name] do
			table.insert(open, other)
		end
	end
end
expect(met == #markers("Routes"), "every segment leads to every other")
expect(segments > 60, `{segments} street segments`)

-- Entrances and streets are lit: a working lamp in range with nothing in between. Says
-- nothing about how bright Roblox makes them.
local lamps: { any } = {}
local function collectLamps(node: any)
	for _, item in node.children or {} do
		if item.className:find("Light$") and item.properties.Enabled ~= false then
			table.insert(lamps, { at = at(node), range = item.properties.Range })
		end
		collectLamps(item)
	end
end
collectLamps(map.root)
for _, folder in { "Entrances", "Routes" } do
	for _, marker in markers(folder) do
		local head = at(marker) + Vector3.new(0, 1.5, 0)
		local lit = false
		for _, lamp in lamps do
			local offset = lamp.at - head
			lit = lit
				or (
					offset.Magnitude < lamp.range
					and MapGeometry.ray(map, head, lamp.at - offset.Unit * 0.8) == nil
				)
		end
		expect(lit, `{marker.name} is lit`)
	end
end

-- Every accessible floor has room to move, not just a path across it.
for _, floor in markers("Floors") do
	local size, middle = floor.properties.Size, at(floor)
	local y = middle.Y - size[2] / 2
	local open = 0
	for x = middle.X - size[1] / 2 + 0.5, middle.X + size[1] / 2 do
		for z = middle.Z - size[3] / 2 + 0.5, middle.Z + size[3] / 2 do
			local cell = MapGeometry.spot(grid, x, y, z)
			open += if cell and cell.reached and math.abs(cell.y - y) < 0.6 then 1 else 0
		end
	end
	expect(open / (size[1] * size[3]) > 0.3, `{floor.name} is mostly walkable ({open} studs)`)
end

-- Each way into the station, alone, leads to every floor.
local exits: { [string]: { any } } = {}
for _, marker in markers("Entrances") do
	local a = marker.attributes
	if a.Ground then
		exits[a.Building] = exits[a.Building] or {}
		table.insert(exits[a.Building], marker)
		expect(a.Width >= 5, `{marker.name} is {a.Width} studs wide`)
	end
end
for building, list in exits do
	expect(#list >= 2, `{building} has {#list} ground exits`)
end
local function block(marker: any): any
	local position, half = at(marker), marker.attributes.Width / 2 + 0.5
	return {
		Vector3.new(position.X - half, position.Y - ROOT, position.Z - half),
		Vector3.new(position.X + half, position.Y + 6, position.Z + half),
	}
end
local function box(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number): any
	return { Vector3.new(x1, y1, z1), Vector3.new(x2, y2, z2) }
end
local INTERIOR_STAIR, FIRE_STAIR = box(-65, 0, -47, -50.5, 40, -45), box(-49.5, 0, -72, -44, 40, -60.5)
local function upstairs(closed: { any }): (boolean, boolean, boolean)
	MapGeometry.flood(grid, start, closed)
	local function open(x: number, y: number, z: number): boolean
		local cell = MapGeometry.spot(grid, x, y, z)
		return cell ~= nil and cell.reached
	end
	return open(-43, 0.5, -38.5), open(-30, 14.5, -39.4), open(-44, 28.5, -40)
end
for _, only in exits.PoliceStation do
	local closed = { FIRE_STAIR }
	for _, marker in exits.PoliceStation do
		if marker ~= only then
			table.insert(closed, block(marker))
		end
	end
	local ground, second, roof = upstairs(closed)
	expect(ground and second and roof, `{only.name} alone reaches every floor`)
end
local _, second, roof = upstairs({ INTERIOR_STAIR })
expect(second and roof, "the fire stair is a second way up")
_, second, roof = upstairs({ FIRE_STAIR })
expect(second and roof, "the inside stairs are enough")

-- Stairs a standard R15 body can use: not too steep, wide enough for two.
local ramps = 0
for _, part in map.solids do
	if part.name == "Ramp" then
		ramps += 1
		local slope = math.deg(math.acos(math.abs(part.frame.UpVector.Y)))
		expect(slope <= 40 and slope > 5, `{part.path} slope {slope}`)
		expect(part.size.X >= 5, `{part.path} is {part.size.X} studs wide`)
	end
end
expect(ramps >= 6, `{ramps} flights`)

-- Sight, shots and reach through the station's floors and windows ---------------------------
local function clear(from: any, to: any, reach: boolean?): boolean
	return MapGeometry.ray(map, from, to, reach) == nil
end
local lobby, office = Vector3.new(-37, 4.5, -30.6), Vector3.new(-37, 18.5, -30.6)
local roofSpot = Vector3.new(-37, 32.5, -30.6)
expect(not clear(lobby, office), "the first ceiling blocks sight, shots and possession")
expect(not clear(office, roofSpot), "so does the roof")
expect(not clear(lobby, office, true) and not clear(office, roofSpot, true), "and claws")
expect(not clear(Vector3.new(-43, 4.5, -38.5), Vector3.new(-43, 4.5, -8)), "walls block")
local seen, stopped, tried = 0, 0, 0
for x = -64, -22 do
	local inside, street = Vector3.new(x, 18.5, -21), Vector3.new(x, 18.5, -14)
	tried += 1
	if clear(inside, street) then
		seen += 1
		stopped += if clear(inside, street, true) then 0 else 1
	end
end
expect(seen > tried * 0.25, `second-floor windows look onto the street ({seen} of {tried})`)
expect(stopped > 0, "glass stops bodies and claws but not sight")
expect(clear(Vector3.new(-37, 33, -19.6), Vector3.new(0, 4.5, 14)), "the roof overlooks the crossing")

-- A standing camera needs room above it indoors.
for _, spot in { lobby, office, Vector3.new(36, 4.5, -10), Vector3.new(44, 4.5, 52) } do
	expect(clear(spot, spot + Vector3.new(0, 6, 0)), "headroom for the camera")
end

print(`environment.spec: {checks} checks passed`)
if process.args[1] == "--report" then
	print(
		`  playable {bounds.maxX - bounds.minX} x {bounds.maxZ - bounds.minZ} studs, {#reached} walkable cells`
	)
	local instances, solidCount, models = 0, #map.solids, 0
	for class, count in classes do
		instances += count
		models += if class == "Model" then count else 0
	end
	local hiddenParts, small = 0, 0
	for _, part in map.parts do
		hiddenParts += if part.node.properties.Transparency == 1 then 1 else 0
		small += if not part.collides
				and not part.query
				and part.size.X * part.size.Y * part.size.Z < 0.5
				and part.node.properties.Transparency ~= 1
				and not part.node.children
			then 1
			else 0
	end
	print(`  instances {instances}, base parts {#map.parts}, colliding {solidCount}, models {models}`)
	print(`  invisible {hiddenParts}, see-through {transparent}, hidden on Low {small}, signs {guis}`)
	print(`  lights {lights}, lit {lit}, casting shadows {shadowed}`)
	local kinds, total = 0, 0
	for _, count in placed do
		kinds += 1
		total += count
	end
	print(`  kit models placed {total} of {kinds} kinds`)
	print(`  infected {#infected} in {(function()
		local n = 0
		for _ in groups do
			n += 1
		end
		return n
	end)()} groups`)
	print(`  survivors {#survivors}, entrances {#markers("Entrances")}, floors {#markers("Floors")}`)
end
