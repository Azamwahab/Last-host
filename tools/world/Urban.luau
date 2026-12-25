--!strict
--[[
	The fixed P2 urban slice: where everything stands. North is -Z.

	Playable area X -80..80, Z -86..86. Main road along Z, cross street along X at Z 4..24,
	service alleys on all four edges. Closed buildings and road blocks form the boundary.
]]

local Build = require("./Build")
local Kit = require("./Kit")
local Landmarks = require("./Landmarks")
local Structure = require("./Structure")

type Node = Build.Node
type Face = Structure.Face

local v, at, part, detail, place = Build.v, Build.at, Build.part, Build.detail, Build.place

local Urban = {}

Urban.bounds = { minX = -80, maxX = 80, minZ = -86, maxZ = 86 }

-- Ground and roads -----------------------------------------------------------------------

local function ground(): Node
	local list: { Node } = {
		part("Asphalt", v(200, 2, 252), at(0, -1, 0), "asphalt"),
	}
	-- Kerbed blocks: x1, z1, x2, z2, surface
	for _, block in
		{
			{ "BlockNW", -68, -76, -18, -2, "forecourt" },
			{ "BlockStore", 18, -34, 68, -2, "forecourt" },
			{ "BlockNE", 18, -76, 68, -42, "forecourt" },
			{ "BlockSW", -68, 30, -18, 74, "forecourt" },
			{ "BlockSE", 18, 30, 68, 74, "forecourt" },
			-- Pavements
			{ "PavementNW", -18, -76, -12, 4, "sidewalk" },
			{ "PavementNE", 12, -76, 18, -42, "sidewalk" },
			{ "PavementStore", 12, -34, 18, 4, "sidewalk" },
			{ "PavementSW", -18, 24, -12, 74, "sidewalk" },
			{ "PavementSE", 12, 24, 18, 74, "sidewalk" },
			{ "PavementWestN", -68, -2, -18, 4, "sidewalk" },
			{ "PavementEastN", 18, -2, 68, 4, "sidewalk" },
			{ "PavementWestS", -68, 24, -18, 30, "sidewalk" },
			{ "PavementEastS", 18, 24, 68, 30, "sidewalk" },
		}
	do
		local b = block :: any
		table.insert(
			list,
			part(
				b[1],
				v(b[4] - b[2], 0.5, b[5] - b[3]),
				at((b[2] + b[4]) / 2, 0.25, (b[3] + b[5]) / 2),
				b[6],
				{ shadow = false }
			)
		)
	end
	-- Alleys are concrete, laid over the asphalt.
	for _, alley in
		{
			{ "AlleyWest", -80, -86, -68, 86 },
			{ "AlleyEast", 68, -86, 80, 86 },
			{ "AlleyNorth", -68, -86, 68, -76 },
			{ "AlleySouth", -68, 74, 68, 86 },
			{ "AlleyStore", 12, -42, 68, -34 },
		}
	do
		local a = alley :: any
		table.insert(
			list,
			detail(
				a[1],
				v(a[4] - a[2], 0.1, a[5] - a[3]),
				at((a[2] + a[4]) / 2, 0, (a[3] + a[5]) / 2),
				"alley"
			)
		)
	end
	-- Kerb stones along the roads
	for _, kerb in
		{
			{ -12.2, -76, -11.8, 4 },
			{ 11.8, -76, 12.2, -42 },
			{ 11.8, -34, 12.2, 4 },
			{ -12.2, 24, -11.8, 74 },
			{ 11.8, 24, 12.2, 74 },
			{ -68, 3.8, -12, 4.2 },
			{ 12, 3.8, 68, 4.2 },
			{ -68, 23.8, -12, 24.2 },
			{ 12, 23.8, 68, 24.2 },
		}
	do
		table.insert(
			list,
			detail(
				"Kerb",
				v(kerb[3] - kerb[1], 0.6, kerb[4] - kerb[2]),
				at((kerb[1] + kerb[3]) / 2, 0.27, (kerb[2] + kerb[4]) / 2),
				"curb"
			)
		)
	end
	return Build.model("Ground", list)
end

local function markings(): Node
	local list: { Node } = {}
	local function stripe(
		name: string,
		w: number,
		d: number,
		x: number,
		z: number,
		style: string,
		yaw: number?
	)
		table.insert(list, detail(name, v(w, 0.06, d), at(x, 0.05, z, yaw), style))
	end
	-- Main road: double line, broken at the junction and crossings
	for _, run in { { -112, -8 }, { 36, 112 } } do
		for _, x in { -0.4, 0.4 } do
			stripe("CentreLine", 0.35, run[2] - run[1], x, (run[1] + run[2]) / 2, "paintOchre")
		end
		for _, x in { -11, 11 } do
			stripe("EdgeLine", 0.3, run[2] - run[1], x, (run[1] + run[2]) / 2, "paint")
		end
	end
	-- Cross street: dashes
	for _, side in { -1, 1 } do
		for index = 0, 5 do
			stripe("Dash", 5, 0.4, side * (26 + index * 11), 14, "paint")
		end
	end
	-- Zebra crossings on all four arms
	for index = 0, 6 do
		local offset = -9.6 + index * 3.2
		stripe("Zebra", 1.8, 7, offset, -2.4, "paint")
		stripe("Zebra", 1.8, 7, offset, 30.4, "paint")
		if index < 6 then
			stripe("Zebra", 7, 1.8, -16.4, 6 + index * 3.2, "paint")
			stripe("Zebra", 7, 1.8, 16.4, 6 + index * 3.2, "paint")
		end
	end
	stripe("StopLine", 10, 0.7, -5.6, -7.4, "paint")
	stripe("StopLine", 10, 0.7, 5.6, 35.4, "paint")
	stripe("StopLine", 0.7, 9, -21.4, 18.8, "paint")
	stripe("StopLine", 0.7, 9, 21.4, 9.2, "paint")
	-- Tactile strips at the kerbs
	for _, spot in { { -15, 3, 5, 1.2 }, { 15, 3, 5, 1.2 }, { -15, 25, 5, 1.2 }, { 15, 25, 5, 1.2 } } do
		table.insert(
			list,
			detail("Tactile", v(spot[3], 0.08, spot[4]), at(spot[1], 0.52, spot[2]), "paintOchre")
		)
	end
	-- Repairs, covers and tyre marks
	for _, patch in
		{
			{ -6, -34, 7, 11, 4 },
			{ 6, 48, 6, 14, -3 },
			{ -44, 9, 12, 6, 2 },
			{ 58, 20, 10, 5, -5 },
			{ 4, -70, 8, 9, 0 },
		}
	do
		stripe("Patch", patch[3], patch[4], patch[1], patch[2], "asphaltWorn", patch[5])
	end
	for _, spot in { { 4, -24 }, { -5, 56 }, { -34, 18 }, { 34, 8 }, { 74, -20 }, { -74, 50 } } do
		table.insert(
			list,
			Build.pole("Cover", 2.6, 0.1, at(spot[1], 0.05, spot[2]), "metalDark", { detail = true })
		)
	end
	for _, mark in { { -7.6, -20, 12 }, { -4.4, -21, 12 }, { 8, 40, -9 } } do
		stripe("Skid", 0.7, 16, mark[1], mark[2], "black", mark[3])
	end
	-- Parking bays behind the apartments
	for index = 0, 5 do
		table.insert(list, detail("Bay", v(0.3, 0.06, 11), at(-64 + index * 8.4, 0.53, 67), "paint"))
	end
	return Build.model("Markings", list)
end

-- Closed buildings -----------------------------------------------------------------------

local SHOPS: { string } = { "shutter", "lit", "shutter", "dark", "door" }

local function shells(): { Node }
	local list: { Node } = {}
	local function add(node: Node)
		table.insert(list, node)
	end

	-- Hollis Exchange: brick office block north of the store
	add(Structure.shell({
		name = "HollisExchange",
		x = 44,
		z = -58,
		width = 46,
		depth = 32,
		wall = "brick",
		faces = {
			west = {
				width = 32,
				floors = 3,
				bays = 4,
				wall = "brick",
				trim = "cream",
				pilasters = true,
				lit = 7,
				ground = { "shutter", "lit", "door", "shutter" },
				awning = "fabricOchre",
				sign = { text = "HOLLIS EXCHANGE", board = "metalDark", ink = "D8C9A8", w = 20 },
			},
			south = {
				width = 46,
				floors = 3,
				bays = 5,
				wall = "brick",
				trim = "cream",
				lit = 11,
				ground = { "blank", "garage", "blank", "door", "blank" },
			},
			north = {
				width = 46,
				floors = 3,
				bays = 5,
				wall = "brick",
				trim = "cream",
				plain = true,
				ground = { "garage", "blank", "shutter", "blank", "blank" },
			},
			east = {
				width = 32,
				floors = 3,
				bays = 4,
				wall = "brick",
				trim = "cream",
				plain = true,
				ground = { "shutter", "blank", "garage", "blank" },
			},
		},
		roof = {
			Kit.WaterTank(),
			Build.place(Kit.AirUnit(), -14, 0, 6),
			Build.place(Kit.AirUnit(), 14, 0, -6, 90),
		},
	}))
	-- Mercer Court: apartments with balconies
	add(Structure.shell({
		name = "MercerCourt",
		x = -51,
		z = 46,
		width = 30,
		depth = 28,
		wall = "brickOchre",
		faces = {
			north = {
				width = 30,
				floors = 4,
				bays = 4,
				wall = "brickOchre",
				trim = "concrete",
				balconies = true,
				lit = 6,
				ground = { "dark", "door", "blank", "dark" },
				floorHeight = 10.5,
				sign = { text = "MERCER COURT", board = "concreteDark", ink = "CFC8B6", w = 14 },
			},
			south = {
				width = 30,
				floors = 4,
				bays = 4,
				wall = "brickOchre",
				trim = "concrete",
				lit = 9,
				ground = { "door", "blank", "garage", "blank" },
				floorHeight = 10.5,
			},
			west = {
				width = 28,
				floors = 4,
				bays = 3,
				wall = "brickOchre",
				trim = "concrete",
				plain = true,
				ground = { "blank", "shutter", "blank" },
				floorHeight = 10.5,
			},
			east = {
				width = 28,
				floors = 4,
				bays = 3,
				wall = "brickOchre",
				trim = "concrete",
				plain = true,
				ground = { "blank" },
				floorHeight = 10.5,
			},
		},
		roof = { Build.place(Kit.Vent(), -8, 0, 4), Build.place(Kit.Antenna(), 9, 0, -5) },
	}))
	-- A low corner cafe beside the apartments
	add(Structure.shell({
		name = "CornerCafe",
		x = -28,
		z = 44,
		width = 16,
		depth = 24,
		wall = "cream",
		faces = {
			east = {
				width = 24,
				floors = 1,
				bays = 3,
				wall = "cream",
				trim = "brickDark",
				pilasters = true,
				lit = 4,
				ground = { "dark", "door", "lit" },
				awning = "fabricBlue",
				sign = { text = "LANTERN CAFE", board = "brickDark", ink = "E4D3AE", lit = true, w = 13 },
			},
			north = {
				width = 16,
				floors = 1,
				bays = 2,
				wall = "cream",
				trim = "brickDark",
				ground = { "shutter", "dark" },
				lit = 5,
			},
			south = {
				width = 16,
				floors = 1,
				bays = 2,
				wall = "cream",
				trim = "brickDark",
				ground = { "door", "blank" },
			},
		},
		roof = { Build.place(Kit.AirUnit(), 0, 0, 3) },
	}))
	-- The two shop rows around the arcade
	add(Structure.shell({
		name = "MarketNorth",
		x = 43,
		z = 39,
		width = 46,
		depth = 14,
		wall = "plasterCool",
		faces = {
			north = {
				width = 46,
				floors = 2,
				bays = 5,
				wall = "plasterCool",
				trim = "concreteDark",
				pilasters = true,
				lit = 6,
				ground = SHOPS,
				awning = "fabricOchre",
				sign = {
					text = "FERRO HARDWARE     ·     ATLAS PHOTO",
					board = "cream",
					ink = "473B32",
					w = 36,
				},
			},
			south = {
				width = 46,
				floors = 0,
				bays = 6,
				wall = "plasterCool",
				trim = "metalDark",
				ground = { "lit", "shutter", "dark", "shutter", "lit", "shutter" },
			},
			west = {
				width = 14,
				floors = 2,
				bays = 1,
				wall = "plasterCool",
				trim = "concreteDark",
				lit = 5,
				ground = { "shutter" },
			},
			east = {
				width = 14,
				floors = 2,
				bays = 1,
				wall = "plasterCool",
				trim = "concreteDark",
				plain = true,
				ground = { "garage" },
			},
		},
		roof = { Build.place(Kit.AirUnit(), -12, 0, 0), Build.place(Kit.Vent(), 10, 0, 2) },
	}))
	add(Structure.shell({
		name = "MarketSouth",
		x = 43,
		z = 65,
		width = 46,
		depth = 14,
		wall = "brickDark",
		faces = {
			north = {
				width = 46,
				floors = 0,
				bays = 6,
				wall = "brickDark",
				trim = "metalDark",
				ground = { "shutter", "dark", "lit", "shutter", "shutter", "lit" },
			},
			south = {
				width = 46,
				floors = 1,
				bays = 5,
				wall = "brickDark",
				trim = "concrete",
				lit = 8,
				ground = { "garage", "blank", "door", "blank", "shutter" },
			},
			west = {
				width = 14,
				floors = 1,
				bays = 1,
				wall = "brickDark",
				trim = "concrete",
				lit = 3,
				ground = { "dark" },
			},
			east = {
				width = 14,
				floors = 1,
				bays = 1,
				wall = "brickDark",
				trim = "concrete",
				plain = true,
				ground = { "door" },
			},
		},
		roof = { Build.place(Kit.AirUnit(), 12, 0, 0, 90) },
	}))
	return list
end

-- The ring of closed blocks around the slice: name, x1, z1, x2, z2, look, floors, wall, trim
local function boundary(): { Node }
	local list: { Node } = {}
	for index, row in
		{
			{ "WestA", -94, -98, -80, -52, "east", 3, "brickDark", "concrete" },
			{ "WestB", -94, -52, -80, -4, "east", 2, "plasterCool", "concreteDark" },
			{ "WestC", -94, 32, -80, 66, "east", 3, "brick", "cream" },
			{ "WestD", -94, 66, -80, 98, "east", 2, "concrete", "concreteDark" },
			{ "EastA", 80, -98, 94, -58, "west", 2, "concrete", "concreteDark" },
			{ "EastB", 80, -58, 94, -4, "west", 3, "brickOchre", "concrete" },
			{ "EastC", 80, 32, 94, 70, "west", 2, "brickDark", "cream" },
			{ "EastD", 80, 70, 94, 98, "west", 3, "plasterCool", "concreteDark" },
			{ "NorthA", -80, -98, -48, -86, "south", 2, "concrete", "concreteDark" },
			{ "NorthB", -48, -98, -18, -86, "south", 3, "brick", "cream" },
			{ "NorthC", 18, -98, 50, -86, "south", 4, "plasterCool", "concreteDark" },
			{ "NorthD", 50, -98, 80, -86, "south", 2, "brickDark", "concrete" },
			{ "SouthA", -80, 86, -46, 98, "north", 2, "brickDark", "concrete" },
			{ "SouthB", -46, 86, -18, 98, "north", 3, "concrete", "concreteDark" },
			{ "SouthC", 18, 86, 48, 98, "north", 3, "brickOchre", "cream" },
			{ "SouthD", 48, 86, 80, 98, "north", 2, "plasterCool", "concreteDark" },
		}
	do
		local b = row :: any
		local width, depth = b[4] - b[2], b[5] - b[3]
		local across = if b[6] == "east" or b[6] == "west" then depth else width
		local bays = math.max(3, math.floor(across / 8 + 0.5))
		local modules = { "shutter", "blank", "door", "blank", "garage", "blank" }
		local face: Face = {
			width = across,
			floors = b[7],
			bays = bays,
			wall = b[8],
			trim = b[9],
			lit = 9 + index % 4,
			ground = { modules[index % 6 + 1], "blank", modules[(index + 2) % 6 + 1] },
		}
		table.insert(
			list,
			Structure.shell({
				name = b[1],
				x = (b[2] + b[4]) / 2,
				z = (b[3] + b[5]) / 2,
				width = width,
				depth = depth,
				wall = b[8],
				faces = { [b[6]] = face },
				attributes = { Boundary = true },
			})
		)
	end
	return list
end

-- What closes the four road ends. The wall nobody sees stands inside a barrier everybody sees.
local function roadblocks(): Node
	return Build.model("Roadblocks", {
		-- North: stacked containers and a fence
		place(Kit.Container("4F5F66"), -7, 0, -91),
		place(Kit.Container("6A5648"), -5.5, 9, -91.5, 4),
		place(Kit.Container("56604E"), 11, 0, -95, -12),
		place(Kit.Fence(14), 11, 0, -88.5),
		place(Kit.JerseyBarrier(), 8, 0, -86.2),
		Build.unseen("ClosedNorth", v(38, 30, 1), at(0, 15, -89), false),
		-- South: a truck across the road
		place(Kit.BoxTruck(), -4, 0, 91, 90),
		place(Kit.Fence(16), 10, 0, 88.4),
		place(Kit.Fence(8), -14, 0, 88.4),
		place(Kit.JerseyBarrier(), 9, 0, 86),
		Build.unseen("ClosedSouth", v(38, 30, 1), at(0, 15, 88.8), false),
		-- West: containers end to end
		place(Kit.Container("6A5648"), -85, 0, 7, 90),
		place(Kit.Container("4F5F66"), -85.5, 9, 9, 86),
		place(Kit.Fence(14), -81.4, 0, 25, 90),
		place(Kit.Container("56604E"), -90, 0, 24, 100),
		Build.unseen("ClosedWest", v(1, 30, 38), at(-81.6, 15, 14), false),
		-- East: the abandoned military line
		place(Kit.JerseyBarrier(), 80, 0, 4, 90),
		place(Kit.JerseyBarrier(), 80, 0, 12.4, 90),
		place(Kit.JerseyBarrier(), 80, 0, 20.8, 90),
		place(Kit.Fence(36), 81.6, 0, 14, 90),
		place(Kit.Van("moss", nil, nil, false), 87, 0, 8, 80),
		place(Kit.Container("56604E"), 90, 0, 22, 84),
		Build.sign(
			"Line",
			"QUARANTINE LINE  -  NO EXIT",
			v(18, 2.4, 0.2),
			at(81.3, 6.2, 14, 90),
			"olive",
			"DADDD8",
			false
		),
		Build.unseen("ClosedEast", v(1, 30, 38), at(82, 15, 14), false),
	})
end

-- Dark blocks past the road ends, so the streets lead somewhere.
local function backdrop(): Node
	local list: { Node } = {}
	for index, tower in
		{
			{ -26, -120, 30, 62 },
			{ 24, -124, 34, 48 },
			{ 0, -140, 24, 80 },
			{ -24, 122, 32, 54 },
			{ 26, 118, 28, 70 },
			{ 2, 138, 26, 44 },
			{ -112, 0, 26, 58 },
			{ -108, 32, 24, 40 },
			{ 112, -4, 26, 46 },
			{ 110, 34, 28, 66 },
		}
	do
		local x, z, width, height = tower[1], tower[2], tower[3], tower[4]
		local body =
			part("Tower", v(width, height, width), at(x, height / 2, z), "concreteDark", { shadow = false })
		body.properties.CanQuery = false
		table.insert(list, body)
		for row = 1, 3 do
			table.insert(
				list,
				detail(
					"Lights",
					v(width + 0.2, 1.2, width * 0.3),
					at(x, height * (0.35 + row * 0.16), z + (index % 3 - 1) * 4),
					if (index + row) % 4 == 0 then "windowWarm" else "windowDim"
				)
			)
		end
	end
	return Build.model("Backdrop", list, { Kind = "Backdrop" })
end

-- Vehicles and street furniture ------------------------------------------------------------

local function vehicles(): Node
	return Build.model("Vehicles", {
		-- Main road north
		place(Kit.Sedan("silver"), -6, 0, -45, 172),
		place(Kit.Sedan("maroon"), 6.4, 0, -60, -14),
		place(Kit.Van("cream", "TOFT & SON", "6A5A48", false), -7.4, 0, -73, 186),
		-- Junction checkpoint and pile-up
		place(Kit.PatrolCar(), -7, 0, 29, 62),
		place(Kit.PatrolCar(), 4.6, 0, -13.5, 108),
		place(Kit.Sedan("graphite"), 7.5, 0, 9, 24),
		-- Cross street
		place(Kit.Van("white", "MEDIC", "8C5A3C", true), -33, 0, 19, 98),
		place(Kit.Sedan("sand"), -52, 0, 8, 90),
		place(Kit.Bus(), 46, 0, 14, 70),
		place(Kit.Sedan("moss"), 72.5, 0, 17, 12),
		-- Main road south
		place(Kit.Sedan("navy"), -6.2, 0, 52, -8),
		place(Kit.Sedan("cream"), 6.8, 0, 66, 190),
		-- Yards and lots
		place(Kit.PatrolCar(), -27, 0.5, -9.5, 90),
		place(Kit.Van("silver", "DAYBREAK", "7A6A4C", false), 61, 0.5, -19, 0),
		place(Kit.Sedan("graphite"), -59.7, 0.5, 67, 0),
		place(Kit.Sedan("maroon"), -42.9, 0.5, 66, 184),
	})
end

local function street(): Node
	local list: { Node } = {}
	local function put(node: Node, x: number, y: number, z: number, yaw: number?)
		table.insert(list, place(node, x, y, z, yaw))
	end
	-- Streetlights: arms over the road. Two are out, two near the junction cast shadows.
	put(Kit.Streetlight(true), -13.5, 0.5, -62, -90)
	put(Kit.Streetlight(false), 13.5, 0.5, -48, 90)
	put(Kit.Streetlight(true), -13.5, 0.5, -30, -90)
	put(Kit.Streetlight(true, true), 13.5, 0.5, -11, 90)
	put(Kit.Streetlight(true, true), -13.5, 0.5, 38, -90)
	put(Kit.Streetlight(true), 13.5, 0.5, 58, 90)
	put(Kit.Streetlight(false), -13.5, 0.5, 72, -90)
	put(Kit.Streetlight(true), -38, 0.5, 25.5, 0)
	put(Kit.Streetlight(true), -62, 0.5, 2.4, 180)
	put(Kit.Streetlight(true), 28, 0.5, 25.5, 0)
	put(Kit.Streetlight(true), 60, 0.5, 2.4, 180)
	-- Wall lamps in the alleys: a pole light would block them.
	for _, lamp in
		{
			{ 79.6, -44, 90 },
			{ 79.6, 50, 90 },
			{ -79.6, -30, -90 },
			{ -79.6, 56, -90 },
			{ -34, -85.6, 180 },
			{ 36, -85.6, 180 },
			{ 36, 85.6, 0 },
			{ -40, 85.6, 0 },
			{ 40, -41.6, 180 },
			-- The ends of both avenues, the yard behind the station and the store's dock.
			{ 79.6, -74, 90 },
			{ 79.6, 74, 90 },
			{ 79.6, -5, 90 },
			{ -79.6, -74, -90 },
			{ -79.6, 78, -90 },
			{ -56, -60.4, 0 },
			{ 64, 31.6, 0 },
		}
	do
		local head = detail("WallLamp", v(1.6, 0.6, 0.9), at(0, 10.5, -0.5), "lampWarm", nil, {
			Build.light({
				kind = "Spot",
				range = 30,
				brightness = 2,
				color = "E8C68E",
				angle = 130,
				face = "Bottom",
			}),
		})
		table.insert(
			list,
			place(
				Build.model(
					"WallLamp",
					{ head, detail("Hood", v(2, 0.3, 1.4), at(0, 10.95, -0.6), "metalDark") },
					{ Kind = "Light" }
				),
				lamp[1],
				0,
				lamp[2],
				lamp[3]
			)
		)
	end

	put(Kit.TrafficLight(), 14, 0.5, 1.6, 90)
	put(Kit.TrafficLight(), -14, 0.5, 26.4, -90)
	put(Kit.StreetName("MERCER ST", "HOLLIS AVE"), -16.6, 0.5, 2.6)
	put(Kit.StreetName("MERCER ST", "HOLLIS AVE"), 16.6, 0.5, 25.4)
	put(Kit.UtilityPole(), 78, 0, -66)
	put(Kit.UtilityPole(), 78, 0, -10)
	put(Kit.UtilityPole(), 78, 0, 44)
	for _, span in { { -66, -10 }, { -10, 44 } } do
		for _, x in { 75, 81 } do
			table.insert(
				list,
				detail(
					"Wire",
					v(0.12, 0.12, span[2] - span[1]),
					at(x, 24.4, (span[1] + span[2]) / 2),
					"black"
				)
			)
		end
	end
	put(Kit.Cabinet(), -16.6, 0.5, -52, -90)
	put(Kit.Cabinet(), 16.8, 0.5, 34, 90)
	put(Kit.Cabinet(), -70, 0, 40, 90)
	put(Kit.TrashCan(), -16.8, 0.5, -20)
	put(Kit.TrashCan(), 16.8, 0.5, -6, 40)
	put(Kit.TrashCan(), -22, 0.5, 28.6)
	put(Kit.Hydrant(), -13.6, 0.5, -8)
	put(Kit.Hydrant(), 14, 0.5, 44)
	put(Kit.BusStop(), 34, 0.5, 28, 0)
	put(Kit.Bench(), -16.6, 0.5, 60, -90)
	put(Kit.Planter(), -48, 0.5, 0.4)
	put(Kit.Planter(), -34, 0.5, 0.4)
	put(Kit.Planter(), 16.4, 0.5, -64, 90)
	put(Kit.Kiosk(), -58, 0.5, 27.4, 0)
	put(Kit.VendingMachine(), 18.4, 0.5, -26.5, 90)
	put(Kit.VendingMachine("A88F63"), 18.4, 0.5, -30.5, 90)
	-- Alleys and yards
	put(Kit.Dumpster(), -70.6, 0, -50, -90)
	put(Kit.Dumpster("5A4B42"), -70.6, 0, 62, -90)
	put(Kit.Dumpster(), 27, 0, -36.6, 0)
	put(Kit.Dumpster("4A555C"), 70.6, 0, -56, 90)
	put(Kit.Dumpster(), 70.6, 0, 38, 90)
	put(Kit.Dumpster("5A4B42"), 54, 0, 76.6, 180)
	put(Kit.Crates(), 63.6, 0.5, -31, 12)
	put(Kit.Crates(), 56, 0.5, -5.5, 100)
	put(Kit.Crates(), -78, 0, -14, 80)
	put(Kit.Crates(), 76.6, 0, 66, 70)
	put(Kit.Crates(), -52, 0, -84.4, 5)
	put(Kit.Crates(), -24, 0.5, 71, 15)
	put(Kit.Container("4F5F66"), -44, 0, -82.4, 2)
	-- Forecourt
	table.insert(list, Build.pole("Flagpole", 0.5, 26, at(-60.5, 13.5, -5), "steel"))
	table.insert(list, detail("Flag", v(5.4, 3.2, 0.1), at(-57.6, 24.4, -5), "policeNavy"))
	put(Kit.Planter(), -52, 0.5, -15.6)
	put(Kit.Planter(), -31, 0.5, -16.2)
	return Build.model("Street", list)
end

-- The failed evacuation: a checkpoint at the junction and what people left behind.
local function story(): Node
	local list: { Node } = {}
	local function put(node: Node, x: number, y: number, z: number, yaw: number?)
		table.insert(list, place(node, x, y, z, yaw))
	end
	put(Kit.Sandbags(), -14, 0.5, 6.4 - 6, 90)
	put(Kit.Sandbags(), -4.6, 0, -4, 0)
	put(Kit.Sandbags(), 12.4, 0, 20, 78)
	put(Kit.PoliceBarrier(), 5.4, 0, -4.6, 6)
	put(Kit.PoliceBarrier(), -9.6, 0, 37, -14)
	put(Kit.PoliceBarrier(), 2.4, 0, 36, 9)
	put(Kit.PoliceBarrier(), -24.6, 0, 7, 84)
	put(Kit.JerseyBarrier(), -25, 0, 14.6, 90)
	put(Kit.JerseyBarrier(), 24.4, 0, 20, 96)
	put(Kit.Barrier(8), -4, 0, -84, 5)
	put(Kit.Barrier(8), 5, 0, -80, -8)
	put(Kit.Barrier(8), 4, 0, 81, 4)
	put(Kit.MedicalTent(), 61, 0, 13.4, 0)
	put(Kit.Luggage(), 2, 0, 21, 20)
	put(Kit.Luggage(), -20, 0.5, 0.6, 120)
	put(Kit.Luggage(), 24, 0.5, 0.6, -40)
	put(Kit.Luggage(), 8.6, 0, 76, 60)
	put(Kit.Crates(), -40.5, 0, 14, 25)
	put(Kit.Crates(), 68.6, 0.5, 26.6, 0)
	for _, cone in
		{ { -10.6, -7 }, { 10.4, -6.4 }, { -11, 33.6 }, { 10.6, 32.8 }, { -22, 21.6 }, { 21.6, 12 } }
	do
		put(Kit.Cone(), cone[1], 0, cone[2])
	end
	put(Kit.Banner("EVACUATION  >>  NORTH", 9), -16.4, 0.5, -14.5, -90)
	put(Kit.Banner("KEEP WITHIN THE LINE", 9), 16.6, 0.5, 40.4, 90)
	for _, paper in
		{ { -3, 12, 30 }, { 3.4, 2, 80 }, { -30, 9, 10 }, { 22, 27, 55 }, { -44, -6, 25 }, { 32, 21, 0 } }
	do
		local y = if paper[2] > 24 or paper[2] < 3 then 0.54 else 0.05
		table.insert(list, detail("Papers", v(1.6, 0.05, 1.2), at(paper[1], y, paper[2], paper[3]), "paint"))
	end
	return Build.model("Story", list)
end

-- Descriptor -------------------------------------------------------------------------------

local ROOT = 3 -- height of a standing R15 root above its floor

local function marker(name: string, x: number, y: number, z: number, attributes: { [string]: any }): Node
	local node = Build.unseen(name, v(1, 1, 1), at(x, y, z), false)
	node.properties.CanCollide = false
	node.attributes = attributes
	return node
end

local function region(
	name: string,
	x1: number,
	y1: number,
	z1: number,
	x2: number,
	y2: number,
	z2: number,
	attributes: { [string]: any }
): Node
	local node = Build.unseen(
		name,
		v(x2 - x1, y2 - y1, z2 - z1),
		at((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2),
		false
	)
	node.properties.CanCollide = false
	node.attributes = attributes
	return node
end

local F1, F2, ROOF = table.unpack(Landmarks.policeFloors)

local function descriptor(): Node
	local spawn = marker("PlayerSpawn", -54, F1 + ROOT, -8, {})

	-- The first four repeat the arena's baseline survivors; the rest suit a larger map.
	local survivors = {}
	for index, row in
		{
			{ "Soldier", -10.5, ROOT, 3, "Junction" },
			{ "PoliceOfficer", -38, F1 + ROOT, -10, "Forecourt" },
			{ "Civilian", 39.4, F1 + ROOT, -7.4, "Store" },
			{ "Civilian", 21, F1 + ROOT, 0.6, "CrossStreetEast" },
			{ "PoliceOfficer", -29.5, F2 + ROOT, -29.4, "PoliceUpper" },
			{ "Soldier", -46.5, ROOF + ROOT, -22.4, "PoliceRoof" },
			{ "Civilian", 48.6, F1 + ROOT, -20.5, "Store" },
			{ "Civilian", -46, F1 + ROOT, 28.4, "CrossStreetWest" },
		}
	do
		local r = row :: any
		table.insert(
			survivors,
			marker(
				`Survivor_{index}`,
				r[2],
				r[3],
				r[4],
				{ ClassId = r[1], Zone = r[5], Baseline = index <= 4 }
			)
		)
	end

	-- Groups, not an even sprinkle: hotspots on the roads and in the arcade, quiet yards.
	local infected = {}
	local count = 0
	for _, group in
		{
			{
				"MainStreetNorth",
				0,
				{
					{ -3, -56 },
					{ 1.6, -51 },
					{ -9.6, -60 },
					{ 9.4, -72 },
					{ 0.6, -68 },
					{ 5, -76 },
					{ -2, -80 },
					{ -14.6, -70, 0.5 },
				},
			},
			{ "AlleyNorth", 0, { { -26, -80 }, { 28, -80 }, { 46, -82 }, { 60, -79 } } },
			{ "PoliceYard", 0.5, { { -56, -70 }, { -62, -63 } } },
			{ "PoliceGround", F1, { { -46, -47.6 }, { -29, -46.6 }, { -26, -57 } } },
			{ "PoliceUpper", F2, { { -43, -51 }, { -28, -47 }, { -34, -53 } } },
			{ "PoliceRoof", ROOF, { { -26, -52 } } },
			{ "AlleyStore", 0, { { 34, -38 }, { 47, -38 }, { 60, -38 } } },
			{ "Store", F1, { { 31.4, -20 }, { 24, -14 } } },
			{ "StoreYard", 0.5, { { 55.4, -25 }, { 55, -11 } } },
			{ "AlleyEast", 0, { { 73, -70 }, { 74, -48 }, { 73, -28 }, { 74, -4 } } },
			{ "CrossStreetEast", 0, { { 58, 27, 0.5 }, { 65, 1, 0.5 }, { 70, 5 }, { 73, 26 } } },
			{
				"MarketArcade",
				0.56,
				{ { 30, 52 }, { 36, 50 }, { 41, 54.4 }, { 50, 51 }, { 55, 54 }, { 62, 51 } },
			},
			{
				"MainStreetSouth",
				0,
				{ { 1, 46 }, { 8.6, 53 }, { -1, 62 }, { -8, 70 }, { 2, 74 }, { 14.6, 66, 0.5 } },
			},
			{ "AlleySouth", 0, { { 26, 80 }, { 44, 79 }, { 66, 80 } } },
			{ "SouthLot", 0.5, { { -51, 66 }, { -36, 70 }, { -30, 62 } } },
			{ "AlleyWest", 0, { { -74, 60 }, { -73, 76 } } },
		}
	do
		local g = group :: any
		for _, spot in g[3] do
			count += 1
			table.insert(
				infected,
				marker(
					`Infected_{string.format("%02d", count)}`,
					spot[1],
					(spot[3] or g[2]) + ROOT,
					spot[2],
					{ Group = g[1] }
				)
			)
		end
	end

	local zones = {
		region("Junction", -18, 0, -2, 18, 14, 30, { Kind = "Street" }),
		region("MainStreetNorth", -18, 0, -86, 18, 14, -2, { Kind = "Street" }),
		region("MainStreetSouth", -18, 0, 30, 18, 14, 86, { Kind = "Street" }),
		region("CrossStreetWest", -80, 0, -2, -18, 14, 30, { Kind = "Street" }),
		region("CrossStreetEast", 18, 0, -2, 80, 14, 30, { Kind = "Street" }),
		region("AlleyWest", -80, 0, -86, -68, 14, 86, { Kind = "Alley" }),
		region("AlleyEast", 68, 0, -86, 80, 14, 86, { Kind = "Alley" }),
		region("AlleyNorth", -68, 0, -86, 68, 14, -76, { Kind = "Alley" }),
		region("AlleySouth", -68, 0, 74, 68, 14, 86, { Kind = "Alley" }),
		region("AlleyStore", 18, 0, -42, 68, 14, -32, { Kind = "Alley" }),
		region("Forecourt", -68, 0, -18, -18, 14, -2, { Kind = "Yard" }),
		region("PoliceYard", -68, 0, -76, -18, 14, -60, { Kind = "Yard" }),
		region("StoreYard", 52, 0, -32, 68, 14, -2, { Kind = "Yard" }),
		region("SouthLot", -68, 0, 60, -18, 14, 74, { Kind = "Yard" }),
		region("MarketArcade", 20, 0, 46, 66, 14, 58, { Kind = "Interior" }),
		region("Store", 20, F1, -32, 52, 12.5, -4, { Kind = "Interior" }),
		region("PoliceGround", -66, F1, -60, -20, 13.5, -18, { Kind = "Interior" }),
		region("PoliceUpper", -66, F2, -60, -20, 27.5, -18, { Kind = "Interior" }),
		region("PoliceRoof", -66, ROOF, -60, -20, 40, -18, { Kind = "Rooftop" }),
	}

	local entrances = {}
	for _, row in
		{
			{ "PoliceStation", "Main", -42, F1, -18.5, 8 },
			{ "PoliceStation", "East", -20.5, F1, -38.5, 6 },
			{ "PoliceStation", "West", -65.5, F1, -38.5, 6 },
			{ "PoliceStation", "Rear", -27, F1, -59.5, 6 },
			{ "PoliceStation", "FireDoor", -47, F2, -59.5, 5 },
			{ "PoliceStation", "RoofStair", -57, ROOF, -38.5, 6 },
			{ "PoliceStation", "RoofStairEast", -50.5, ROOF, -41.2, 5 },
			{ "PoliceStation", "RoofFire", -23.5, ROOF, -60, 5 },
			{ "ConvenienceStore", "Main", 33.5, F1, -4.5, 7 },
			{ "ConvenienceStore", "Rear", 47.7, F1, -31.5, 5.4 },
			{ "ConvenienceStore", "Service", 51.5, F1, -22, 5.4 },
			{ "MarketArcade", "West", 20, F1, 52, 12 },
			{ "MarketArcade", "East", 66, F1, 52, 12 },
		}
	do
		local r = row :: any
		table.insert(
			entrances,
			marker(`{r[1]}_{r[2]}`, r[3], r[4] + ROOT, r[5], {
				Building = r[1],
				Kind = r[2],
				Width = r[6],
				Ground = r[4] == F1,
			})
		)
	end

	local floors = {
		region(
			"PoliceStation_Ground",
			-65,
			F1,
			-59,
			-21,
			F1 + 1,
			-19,
			{ Building = "PoliceStation", Level = 1, Rooftop = false }
		),
		region(
			"PoliceStation_Second",
			-65,
			F2,
			-59,
			-21,
			F2 + 1,
			-19,
			{ Building = "PoliceStation", Level = 2, Rooftop = false }
		),
		region(
			"PoliceStation_Roof",
			-65,
			ROOF,
			-59,
			-21,
			ROOF + 1,
			-19,
			{ Building = "PoliceStation", Level = 3, Rooftop = true }
		),
		region(
			"ConvenienceStore_Ground",
			21,
			F1,
			-31,
			51,
			F1 + 1,
			-5,
			{ Building = "ConvenienceStore", Level = 1, Rooftop = false }
		),
		region(
			"MarketArcade_Ground",
			20,
			F1,
			46,
			66,
			F1 + 1,
			58,
			{ Building = "MarketArcade", Level = 1, Rooftop = false }
		),
	}

	-- Open spots that connect everything. Fleeing survivors choose among them.
	local points = {}
	for index, spot in
		{
			{ 0, 0, -60 },
			{ 0, 0, -36 },
			{ 0, 0, -20 },
			{ 0, 0, 14 },
			{ 0, 0, 44 },
			{ 0, 0, 58 },
			{ 0, 0, 78 },
			{ -15, 0.5, -44 },
			{ 15, 0.5, -56 },
			{ 15, 0.5, 50 },
			{ -15, 0.5, 48 },
			{ -44, 0, 14 },
			{ -72, 0, 14 },
			{ 30, 0, 14 },
			{ 70, 0, 1 },
			{ 40, 0.5, 0.6 },
			{ -74, 0, -70 },
			{ -74, 0, -38 },
			{ -74, 0, 34 },
			{ -74, 0, 80 },
			{ 74, 0, -80 },
			{ 74, 0, -38 },
			{ 74, 0, 32 },
			{ 74, 0, 58 },
			{ 74, 0, 80 },
			{ -60, 0, -80 },
			{ 0, 0, -78 },
			{ 40, 0, -80 },
			{ -40, 0, 80 },
			{ 32, 0, 80 },
			{ 20, 0, -38 },
			{ -48, F1, -10 },
			{ -58, F1, -66 },
			{ -36, F1, -74 },
			{ 60, 0.5, -5 },
			{ -50, 0.5, 62 },
			{ 24, 0.56, 52 },
			{ 48, 0.56, 53 },
			{ -42, F1, -23.6 },
			{ -43, F1, -38.5 },
			{ -60, F1, -30.6 },
			{ -26, F1, -30 },
			{ -38, F1, -47 },
			{ -27, F1, -50 },
			{ -56, F2, -38.5 },
			{ -30, F2, -39.4 },
			{ -51, F2, -31.4 },
			{ -37, F2, -30.6 },
			{ -43, F2, -47 },
			{ -30, F2, -47 },
			{ -47, F2, -65 },
			{ -57, ROOF, -34 },
			{ -44, ROOF, -40 },
			{ -25, ROOF, -40 },
			{ -24, ROOF, -56 },
			{ 31.5, F1, -8 },
			{ 40, F1, -21 },
			{ 47.6, F1, -29.4 },
		}
	do
		table.insert(
			points,
			marker(`Point_{string.format("%02d", index)}`, spot[1], spot[2] + ROOT, spot[3], {})
		)
	end

	-- Straight street segments a body can walk in both directions. Infected without a rig
	-- move along them and nowhere else, so they stay out of walls, buildings and other
	-- floors. Each segment is listed once, at either end. environment.spec walks them all.
	local routes = {}
	for _, node in
		{
			{ "AE1", 74, 0, -80, "AE2 NE3" },
			{ "AE2", 74, 0, -60, "AE3" },
			{ "AE3", 74, 0, -38, "AE4 AS4" },
			{ "AE4", 74, 0, -20, "D4" },
			{ "AE5", 74, 0, 38, "AE6" },
			{ "AE6", 74, 0, 56, "M5" },
			{ "AE7", 74, 0, 72, "AE8 M5" },
			{ "AE8", 74, 0, 80, "ZE3" },
			{ "AS1", 18, 0, -38, "E2 N4" },
			{ "AS2", 32, 0, -38, "AS3" },
			{ "AS3", 48, 0, -38, "AS4" },
			{ "AS4", 64, 0, -38, "" },
			{ "AW1", -74, 0, -80, "AW2 NW1" },
			{ "AW2", -74, 0, -60, "AW3" },
			{ "AW3", -74, 0, -38, "AW4" },
			{ "AW4", -74, 0, -24, "AW5" },
			{ "AW5", -74, 0, -4, "C4" },
			{ "AW6", -74, 0, 34, "AW7 C4" },
			{ "AW7", -74, 0, 48, "AW8 AW9" },
			{ "AW8", -74, 0, 68, "AW9" },
			{ "AW9", -74, 0, 80, "ZW1" },
			{ "C1", -28, 0, 11, "C5 W4" },
			{ "C3", -58, 0, 14, "C4 C6" },
			{ "C4", -72, 0, 14, "" },
			{ "C5", -30, 0.5, 3, "J4" },
			{ "C6", -50, 0.5, 27, "C7" },
			{ "C7", -30, 0.5, 27, "J2" },
			{ "D1", 28, 0, 14, "D2b D8 J5" },
			{ "D10", 64, 0.5, 27, "D2b D7" },
			{ "D2b", 32, 0, 18, "" },
			{ "D2c", 40, 0.5, 3, "D3 E5" },
			{ "D3", 56, 0, 6, "D4 SY" },
			{ "D4", 70, 0, 1, "" },
			{ "D6", 56, 0.5, 24, "D7 D8" },
			{ "D7", 40, 0.5, 27, "" },
			{ "D8", 28, 0.5, 27, "J3" },
			{ "E1", 15, 0.5, -60, "E2" },
			{ "E2", 15, 0.5, -44, "E3 N4" },
			{ "E3", 15, 0.5, -22, "N6" },
			{ "E4", 15, 0.5, -6, "J1 J5" },
			{ "E5", 27, 0.5, 0, "J5" },
			{ "J1", 0, 0, 2, "J2 J4" },
			{ "J2", 0, 0, 14, "J3 J4 W4" },
			{ "J3", 0, 0, 25, "M1 SE" },
			{ "J4", -14, 0, 14, "" },
			{ "J5", 14, 0, 14, "" },
			{ "L1", -24, 0.5, 66, "SW SW2 ZW2" },
			{ "M1", 16, 0.5, 52, "M2 S1 SE" },
			{ "M2", 26, 0.56, 52, "M3" },
			{ "M3", 44, 0.56, 52, "M4" },
			{ "M4", 60, 0.56, 52, "M5" },
			{ "M5", 70, 0, 52, "" },
			{ "N1", 0, 0, -78, "N2" },
			{ "N2", 0, 0, -66, "N3 NE1" },
			{ "N3", 0, 0, -54, "W1 Y3" },
			{ "N4", 1, 0, -40, "N5" },
			{ "N5", 1, 0, -28, "N6" },
			{ "N6", 0, 0, -18, "W3 W4" },
			{ "NE1", 20, 0, -80, "NE2" },
			{ "NE2", 40, 0, -80, "NE3" },
			{ "NE3", 58, 0, -80, "" },
			{ "NW1", -60, 0, -79, "Y1 Y2" },
			{ "NW3", -20, 0, -80, "W1 Y2 Y3" },
			{ "S1", 0, 0, 34, "S2" },
			{ "S2", 0, 0, 44, "S3" },
			{ "S3", 0, 0, 56, "S4" },
			{ "S4", 0, 0, 68, "S5 SW2" },
			{ "S5", 0, 0, 78, "ZE1 ZW3" },
			{ "SE", 15, 0.5, 50, "SE2" },
			{ "SE2", 15, 0.5, 72, "ZE1" },
			{ "SW", -15, 0.5, 48, "" },
			{ "SW2", -15, 0.5, 66, "" },
			{ "SY", 60, 0.5, -8, "" },
			{ "W1", -15, 0.5, -66, "W2" },
			{ "W2", -15, 0.5, -44, "W3" },
			{ "W3", -15, 0.5, -26, "W4" },
			{ "W4", -15, 0.5, -8, "" },
			{ "Y1", -58, 0.5, -68, "" },
			{ "Y2", -40, 0.5, -70, "" },
			{ "Y3", -22, 0.5, -68, "" },
			{ "ZE1", 18, 0, 80, "ZE2" },
			{ "ZE2", 34, 0, 80, "ZE3" },
			{ "ZE3", 54, 0, 80, "" },
			{ "ZW1", -56, 0, 80, "ZW2" },
			{ "ZW2", -38, 0, 80, "ZW3" },
			{ "ZW3", -20, 0, 80, "" },
		} :: { any }
	do
		table.insert(
			routes,
			marker(
				`Route_{node[1]}`,
				node[2],
				node[3] + ROOT,
				node[4],
				{ Links = (node[5]:gsub("%S+", "Route_%0")) }
			)
		)
	end

	return Build.folder("Descriptor", {
		spawn,
		Build.folder("Survivors", survivors),
		Build.folder("Infected", infected),
		Build.folder("Zones", zones),
		Build.folder("Entrances", entrances),
		Build.folder("Floors", floors),
		Build.folder("NavPoints", points),
		Build.folder("Routes", routes),
	})
end

function Urban.build(): Node
	local buildings = { Landmarks.police(), Landmarks.store(), Landmarks.arcade() }
	for _, shell in shells() do
		table.insert(buildings, shell)
	end
	local node = Build.model("UrbanMap", {
		ground(),
		markings(),
		Build.folder("Buildings", buildings),
		Build.folder("Boundary", boundary()),
		roadblocks(),
		backdrop(),
		vehicles(),
		street(),
		story(),
		descriptor(),
	}, Urban.bounds)
	return node
end

return Urban
