--!strict
--[[
	The enterable buildings, authored in map coordinates (north is -Z). Dimensions leave at
	least 5 studs of clear width in every doorway and 7 on every main stair.
]]

local Build = require("./Build")
local Kit = require("./Kit")
local Structure = require("./Structure")

type Node = Build.Node

local v, at, part, detail, place = Build.v, Build.at, Build.part, Build.detail, Build.place

local Landmarks = {}

local function collect(): ({ Node }, (any) -> ())
	local list: { Node } = {}
	-- Accepts one node or a list of them.
	return list,
		function(item: any)
			if item.className then
				table.insert(list, item)
			else
				for _, node in item do
					table.insert(list, node)
				end
			end
		end
end

local GROUND = 0.5 -- every block stands on a half-stud kerb

-- Police station --------------------------------------------------------------------------

local W, E, S, N = -66, -20, -18, -60
Landmarks.policeFloors = { GROUND, 14.5, 28.5 }
local STORY = 14

local function stairwell(add: (any) -> (), y: number)
	local style = "tile"
	add(Structure.flight({
		x = -61.5,
		y = y,
		z = -44,
		toward = "-z",
		rise = 7,
		run = 10,
		width = 7,
		steps = 7,
		style = style,
	}))
	add(Structure.slab("Landing", -65, -59, -50.5, -54, y + 7, style))
	add(Structure.flight({
		x = -54,
		y = y + 7,
		z = -54,
		toward = "+z",
		rise = 7,
		run = 10,
		width = 7,
		steps = 7,
		style = style,
	}))
end

function Landmarks.police(): Node
	local wall, inner, trim = "policeWall", "plaster", "policeNavy"
	local F1, F2, ROOF = GROUND, 14.5, 28.5

	-- Shell: exterior walls of both floors
	local shell, addShell = collect()
	local function outer(
		axis: "x" | "z",
		line: number,
		outside: number,
		y: number,
		openings: { Structure.Opening }
	)
		local from, to = if axis == "x" then W else N + 1, if axis == "x" then E else S - 1
		addShell(Structure.wall({
			axis = axis,
			from = from,
			to = to,
			at = line,
			y = y,
			h = 13,
			style = wall,
			outside = outside,
			trim = trim,
			openings = openings,
		}))
	end
	outer("x", S - 0.5, 1, F1, {
		{ kind = "window", c = -59, w = 6, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -49.5, w = 4, lo = 1.5, hi = 9.5 },
		{ kind = "door", c = -42, w = 8, hi = 9.5 },
		{ kind = "window", c = -34.5, w = 4, lo = 1.5, hi = 9.5 },
		{ kind = "boarded", c = -26, w = 7, lo = 3.5, hi = 9.5 },
	})
	outer("z", E - 0.5, 1, F1, {
		{ kind = "window", c = -26, w = 6, lo = 3.5, hi = 9.5 },
		{ kind = "door", c = -38.5, w = 6, hi = 9.5 },
		{ kind = "window", c = -51, w = 5, lo = 6.5, hi = 9.5 },
	})
	outer("z", W + 0.5, -1, F1, {
		{ kind = "boarded", c = -26, w = 6, lo = 3.5, hi = 9.5 },
		{ kind = "door", c = -38.5, w = 6, hi = 9.5 },
		{ kind = "window", c = -50, w = 4, lo = 6.5, hi = 9.5 },
	})
	outer("x", N + 0.5, -1, F1, {
		{ kind = "window", c = -42, w = 6, lo = 7, hi = 9.5 },
		{ kind = "door", c = -27, w = 6, hi = 9.5 },
	})
	local front = {}
	for index, c in { -61, -52, -42.5, -33, -25 } do
		-- One smashed pane, so the front office can be shot out of and into.
		table.insert(
			front,
			{ kind = if index == 4 then "broken" else "window", c = c, w = 5.5, lo = 3.5, hi = 9.5 }
		)
	end
	outer("x", S - 0.5, 1, F2, front)
	outer("z", E - 0.5, 1, F2, {
		{ kind = "window", c = -23, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "broken", c = -30.5, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -38.5, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -47, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -55, w = 5, lo = 3.5, hi = 9.5 },
	})
	outer("z", W + 0.5, -1, F2, {
		{ kind = "window", c = -23, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -30.5, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -38.5, w = 5, lo = 3.5, hi = 9.5 },
		{ kind = "window", c = -50, w = 4, lo = 3.5, hi = 9.5 },
	})
	outer("x", N + 0.5, -1, F2, {
		{ kind = "door", c = -47, w = 5, hi = 9.5 },
		{ kind = "window", c = -28, w = 6, lo = 3.5, hi = 9.5 },
	})

	-- Facade dressing: plinth, navy band, piers and cornice
	local face, addFace = collect()
	for _, run in { { -66, -46.4 }, { -37.6, -20 } } do
		addFace(
			detail(
				"Plinth",
				v(run[2] - run[1], 1.3, 0.35),
				at((run[1] + run[2]) / 2, F1 + 0.65, S + 0.1),
				"concreteDark"
			)
		)
	end
	for _, run in { { -60, -42 }, { -35, -18 } } do
		addFace(
			detail(
				"Plinth",
				v(0.35, 1.3, run[2] - run[1]),
				at(E + 0.1, F1 + 0.65, (run[1] + run[2]) / 2),
				"concreteDark"
			)
		)
	end
	for _, y in { 13.4, 27.6 } do
		addFace(detail("BandS", v(47, 1.8, 0.7), at(-43, y, S + 0.1), trim))
		addFace(detail("BandE", v(0.7, 1.8, 43), at(E + 0.1, y, -39), trim))
		addFace(detail("BandW", v(0.7, 1.8, 43), at(W - 0.1, y, -39), trim))
		addFace(detail("BandN", v(47, 1.8, 0.7), at(-43, y, N - 0.1), trim))
	end
	for _, x in { -65.3, -56.5, -47.3, -37.8, -29, -20.7 } do
		local tall = x == -47.3 or x == -37.8
		addFace(
			detail(
				"PierS",
				v(1.3, if tall then 13 else 27, 0.6),
				at(x, if tall then F2 + 6.5 else F1 + 13.5, S + 0.1),
				"cream"
			)
		)
	end
	for _, z in { -18.7, -34.3, -43, -59.3 } do
		addFace(detail("PierE", v(0.6, 27, 1.3), at(E + 0.1, F1 + 13.5, z), "cream"))
	end
	addFace(part("Canopy", v(14, 0.8, 6), at(-42, 11.4, S + 3), trim))
	for _, x in { -48, -36 } do
		addFace(Build.pole("CanopyPost", 0.7, 10.5, at(x, F1 + 5.25, S + 5.4), "cream"))
	end
	addFace(
		Build.sign(
			"NamePolice",
			"POLICE",
			v(16, 3, 0.4),
			at(-42, 13.6, S + 0.7, 180),
			trim,
			"DADDD8",
			true,
			Build.light({
				kind = "Surface",
				range = 18,
				brightness = 1.3,
				color = "C9D6DE",
				angle = 140,
				face = "Front",
			})
		)
	)
	addFace(
		Build.sign(
			"NameDistrict",
			"CENTRAL DISTRICT  12",
			v(12, 1.1, 0.2),
			at(-42, 11.4, S + 6.15, 180),
			"cream",
			"2B3A4B"
		)
	)
	addFace(
		Build.sign("NameEast", "POLICE", v(10, 2.4, 0.4), at(E + 0.7, 13.6, -38.5, -90), trim, "DADDD8", true)
	)
	for _, x in { -47, -37 } do
		addFace(
			detail(
				"EntryLamp",
				v(0.7, 1.4, 0.7),
				at(x, F1 + 8.6, S + 0.5),
				{ color = "8AA0BE", material = "Neon" },
				nil,
				{
					Build.light({ kind = "Point", range = 14, brightness = 1.1, color = "A9BCD6" }),
				}
			)
		)
	end
	addFace(detail("ExitLampE", v(0.5, 0.6, 1.6), at(E + 0.3, F1 + 10.6, -38.5), "lampWarm"))
	addFace(detail("ExitLampN", v(1.6, 0.6, 0.5), at(-27, F1 + 10.6, N - 0.3), "lampWarm", nil, {
		Build.light({ kind = "Point", range = 18, brightness = 1.2, color = "E8C68E" }),
	}))

	-- Ground floor
	local ground, addG = collect()
	addG(Structure.slab("Floor", W, N, E, S, F1 + 0.02, "tile", 0.5))
	local function partition(
		add: (any) -> (),
		axis: "x" | "z",
		from: number,
		to: number,
		line: number,
		y: number,
		openings: { Structure.Opening }?
	)
		add(Structure.wall({
			axis = axis,
			from = from,
			to = to,
			at = line,
			y = y,
			h = 13,
			t = 0.8,
			style = inner,
			trim = "wood",
			openings = openings,
		}))
	end
	partition(addG, "z", -34, -19, -52, F1, { { kind = "door", c = -26, w = 5, hi = 9 } })
	partition(addG, "z", -34, -19, -32, F1, { { kind = "door", c = -26, w = 5, hi = 9 } })
	partition(addG, "x", -65, -21, -34, F1, {
		{ kind = "door", c = -60, w = 5, hi = 9 },
		{ kind = "arch", c = -48.5, w = 6, hi = 9 },
		{ kind = "arch", c = -35.5, w = 6, hi = 9 },
		{ kind = "door", c = -26, w = 5, hi = 9 },
	})
	partition(addG, "x", -65, -21, -43, F1, {
		{ kind = "arch", c = -61.5, w = 7, hi = 11 },
		{ kind = "door", c = -42, w = 6, hi = 9 },
		{ kind = "door", c = -27, w = 5, hi = 9 },
	})
	partition(addG, "z", -59, -43.4, -50, F1)
	partition(addG, "z", -59, -43.4, -34, F1, { { kind = "door", c = -48, w = 5, hi = 9 } })
	-- Lobby
	addG(part("ReceptionDesk", v(8, 3.4, 2), at(-42, F1 + 1.7, -29), "wood"))
	addG(detail("ReceptionTop", v(8.6, 0.3, 2.6), at(-42, F1 + 3.5, -29), "steel"))
	addG(detail("ReceptionFace", v(8.05, 1, 0.1), at(-42, F1 + 1.9, -27.97), trim))
	addG(detail("ReceptionScreen", v(2, 1.3, 0.2), at(-43.6, F1 + 4.4, -29.3), "black"))
	addG(
		Build.sign(
			"LobbyName",
			"CENTRAL DISTRICT POLICE",
			v(9, 1.6, 0.2),
			at(-42, F1 + 10, -33.5, 180),
			trim,
			"DADDD8",
			true
		)
	)
	addG(detail("NoticeBoard", v(5, 3, 0.15), at(-42, F1 + 6.2, -33.5), "fabricOchre"))
	addG(place(Kit.Bench(), -49, F1, -20.6, 180))
	addG(place(Kit.Bench(), -35, F1, -20.6, 180))
	addG(place(Kit.Luggage(), -45, F1, -22.6, 30))
	addG(place(Kit.CeilingLight(true, false, 26), -42, F1 + 12.6, -24.5))
	-- Interview room and front office
	addG(place(Kit.Desk(), -60, F1, -26, 90))
	addG(place(Kit.Chair(), -57.4, F1, -26, 90))
	addG(place(Kit.Chair(), -63, F1, -26.5, -80))
	addG(place(Kit.Cabinets(3), -62.2, F1, -20.2, 180))
	addG(place(Kit.CeilingLight(false), -59, F1 + 12.6, -26))
	addG(place(Kit.Desk(), -24.2, F1, -21.6, 180))
	addG(place(Kit.Chair(), -24.2, F1, -24.6, 10))
	addG(place(Kit.Cabinets(2), -30.4, F1, -20.4, 90))
	addG(place(Kit.CeilingLight(false), -26, F1 + 12.6, -27))
	-- Corridor
	addG(place(Kit.CeilingLight(true, false, 24), -43, F1 + 12.6, -38.5))
	addG(
		Build.sign(
			"Exit",
			"EXIT",
			v(3, 1, 0.2),
			at(-21.3, F1 + 10.6, -38.5, 90),
			{ color = "4C6350", material = "SmoothPlastic" },
			"DADDD8",
			true
		)
	)
	for _, run in { { -65, -63 }, { -57.1, -52 }, { -45.1, -38.9 }, { -32.1, -29 }, { -23, -21 } } do
		addG(
			detail(
				"CorridorLine",
				v(run[2] - run[1], 1, 0.1),
				at((run[1] + run[2]) / 2, F1 + 3.4, -34.45),
				trim
			)
		)
	end
	-- Holding area: two open cells
	addG(Structure.wall({
		axis = "z",
		from = -59,
		to = -52,
		at = -42,
		y = F1,
		h = 13,
		t = 0.6,
		style = "concrete",
	}))
	for _, cell in { { -49.6, -42.3, -45.5 }, { -41.7, -34.4, -38.4 } } do
		local gap = 2.6 -- half a doorway
		for _, side in { { cell[1], cell[3] - gap }, { cell[3] + gap, cell[2] } } do
			local width = side[2] - side[1]
			if width > 0.2 then
				addG(
					Build.unseen("Bars", v(width, 11, 0.3), at((side[1] + side[2]) / 2, F1 + 5.5, -52), false)
				)
				addG(
					detail(
						"BarRail",
						v(width, 0.3, 0.3),
						at((side[1] + side[2]) / 2, F1 + 5, -52),
						"metalDark"
					)
				)
				for index = 0, math.floor(width) do
					addG(
						detail(
							"Bar",
							v(0.2, 11, 0.2),
							at(side[1] + math.min(index + 0.1, width), F1 + 5.5, -52),
							"steel"
						)
					)
				end
			end
		end
		addG(part("Cot", v(5.4, 1.4, 1.8), at((cell[1] + cell[2]) / 2, F1 + 0.7, -58), "metal"))
	end
	addG(detail("BarHead", v(15.4, 2, 0.4), at(-42, F1 + 12, -52), "concrete"))
	addG(place(Kit.CeilingLight(true, true, 18), -42, F1 + 12.6, -47.5))
	-- Storage and rear exit
	addG(place(Kit.Lockers(4), -32.6, F1, -54.6, -90))
	addG(place(Kit.Cabinets(3), -21.95, F1, -47.4, 90))
	addG(place(Kit.Crates(), -22.8, F1, -56.4, 80))
	addG(place(Kit.CeilingLight(false), -27, F1 + 12.6, -51))
	addG(detail("StairSign", v(3, 1, 0.15), at(-54, F1 + 8, -42.5), trim))

	-- Stairwell, all floors
	local stairs, addT = collect()
	stairwell(addT, F1)
	stairwell(addT, F2)
	addT(part("Spine", v(0.5, 28, 10), at(-57.75, F1 + 14, -49), inner))
	addT(place(Kit.CeilingLight(true, false, 24), -54, F2 + 12.7, -57))
	addT(detail("LandingLamp", v(3, 0.3, 0.4), at(-57.75, F1 + 12, -58.8), "lampCool", nil, {
		Build.light({ kind = "Point", range = 16, brightness = 1.1, color = "CFE1E1" }),
	}))

	-- Second floor
	local upper, addU = collect()
	addU(Structure.slab("FloorSouth", W, -44, E, S, F2, "concrete"))
	addU(Structure.slab("FloorNorth", -50.5, N, E, -44, F2, "concrete"))
	addU(detail("CarpetSouth", v(43.6, 0.06, 14.4), at(-43, F2 + 0.03, -26.6), "carpet"))
	addU(detail("CarpetNorth", v(14.6, 0.06, 15.2), at(-28.4, F2 + 0.03, -51.4), "carpet"))
	partition(addU, "x", -65, -21, -34, F2, {
		{ kind = "door", c = -60, w = 5, hi = 9 },
		{ kind = "door", c = -50, w = 5, hi = 9 },
		{ kind = "arch", c = -40, w = 6, hi = 9 },
		{ kind = "door", c = -25, w = 5, hi = 9 },
	})
	partition(addU, "z", -34, -19, -46, F2, { { kind = "door", c = -24.5, w = 5, hi = 9 } })
	partition(addU, "x", -65, -21, -43, F2, {
		{ kind = "arch", c = -57.75, w = 14.5, hi = 11 },
		{ kind = "door", c = -43, w = 5, hi = 9 },
		{ kind = "door", c = -28, w = 5, hi = 9 },
	})
	partition(addU, "z", -59, -43.4, -50, F2)
	partition(addU, "z", -59, -43.4, -36, F2, { { kind = "door", c = -48, w = 5, hi = 9 } })
	-- Briefing room
	addU(part("BriefingTable", v(8, 0.5, 4), at(-55.5, F2 + 2.8, -26.5), "wood"))
	addU(detail("TableLeg", v(6, 2.6, 0.5), at(-55.5, F2 + 1.3, -26.5), "metalDark"))
	for index, spot in { { -58, -23.6, 180 }, { -53, -23.6, 180 }, { -58, -29.4, 0 }, { -52.6, -29.8, 25 } } do
		if index ~= 3 then
			addU(place(Kit.Chair(), spot[1], F2, spot[2], spot[3]))
		end
	end
	addU(detail("MapBoard", v(0.15, 5, 8), at(-46.5, F2 + 6, -30), "paint"))
	addU(detail("MapStreets", v(0.05, 3.6, 0.3), at(-46.6, F2 + 6, -30), "policeNavy"))
	addU(detail("MapStreet", v(0.05, 0.3, 6.4), at(-46.6, F2 + 6, -30), "policeNavy"))
	addU(place(Kit.CeilingLight(true, true, 22), -55.5, F2 + 12.6, -26.5))
	-- Detectives' office: desks turned into a firing line at the street windows
	addU(place(Kit.Desk(), -40.5, F2, -21.6, 180))
	addU(place(Kit.Desk(), -29, F2, -22.4, 170))
	addU(part("TippedDesk", v(6, 3, 0.5), at(-34.6, F2 + 1.5, -28.6, 12), "wood"))
	addU(place(Kit.Cabinets(2), -22, F2, -27, 90))
	addU(place(Kit.Chair(), -39, F2, -24.8, 20))
	addU(place(Kit.Chair(), -30, F2, -26, -160))
	addU(place(Kit.CeilingLight(true, false, 24), -33, F2 + 12.6, -26))
	addU(place(Kit.CeilingLight(false), -33, F2 + 12.6, -21.5))
	-- Corridor and the rooms behind it
	addU(place(Kit.CeilingLight(true, false, 24), -36, F2 + 12.6, -38.5))
	addU(place(Kit.Sandbags(), -24, F2, -36.2, 0))
	addU(place(Kit.Cabinets(4), -40.4, F2, -58, 180))
	addU(place(Kit.Crates(), -39, F2, -54.2, 10))
	addU(
		Build.sign(
			"FireExit",
			"FIRE EXIT",
			v(4, 1, 0.2),
			at(-47, F2 + 10.6, -58.7, 180),
			{ color = "4C6350", material = "SmoothPlastic" },
			"DADDD8",
			true
		)
	)
	addU(place(Kit.Desk(), -26, F2, -52, 180))
	addU(place(Kit.Chair(), -26, F2, -55.4, 0))
	addU(place(Kit.Cabinets(3), -33, F2, -58, 180))
	addU(place(Kit.CeilingLight(true, true, 20), -28, F2 + 12.6, -51))

	-- Rooftop
	local roof, addR = collect()
	addR(Structure.slab("RoofSouth", W, -44, E, S, ROOF, "roof"))
	addR(Structure.slab("RoofNorth", -50.5, N, E, -44, ROOF, "roof"))
	local function parapet(axis: "x" | "z", from: number, to: number, line: number)
		addR(
			Structure.wall({ axis = axis, from = from, to = to, at = line, y = ROOF, h = 2.7, style = wall })
		)
		local middle, length = (from + to) / 2, to - from
		addR(
			if axis == "x"
				then detail("Coping", v(length, 0.4, 1.5), at(middle, ROOF + 2.8, line), "curb")
				else detail("Coping", v(1.5, 0.4, length), at(line, ROOF + 2.8, middle), "curb")
		)
	end
	parapet("x", W, E, S - 0.5)
	parapet("z", N, S - 1, E - 0.5)
	parapet("z", -38, S - 1, W + 0.5)
	parapet("x", -50, -26, N + 0.5) -- open at the fire stair
	-- Stair hut
	addR(Structure.wall({ axis = "z", from = N, to = -38, at = W + 0.5, y = ROOF, h = 10, style = wall }))
	addR(Structure.wall({ axis = "x", from = W + 1, to = -50, at = N + 0.5, y = ROOF, h = 10, style = wall }))
	addR(Structure.wall({
		axis = "z",
		from = N + 1,
		to = -38,
		at = -50.5,
		y = ROOF,
		h = 10,
		style = wall,
		outside = 1,
		trim = trim,
		openings = { { kind = "door", c = -41.2, w = 5, hi = 8.5 } },
	}))
	addR(Structure.wall({
		axis = "x",
		from = W + 1,
		to = -51,
		at = -38.5,
		y = ROOF,
		h = 10,
		style = wall,
		outside = 1,
		trim = trim,
		openings = { { kind = "door", c = -57, w = 6, hi = 8.5 } },
	}))
	addR(Structure.slab("HutRoof", W - 0.4, N - 0.4, -49.6, -37.6, ROOF + 10.8, "roof", 0.8))
	addR(Structure.rail(-65, -43.9, -58, -43.9, ROOF))
	addR(detail("HutLamp", v(1.6, 0.6, 0.5), at(-57, ROOF + 9.4, -37.7), "lampWarm", nil, {
		Build.light({ kind = "Point", range = 24, brightness = 1.5, color = "E8C68E" }),
	}))
	-- Work lights left running, so the whole roof can be read.
	for _, spot in { { -38, -24.4, 0 }, { -27, -56.5, 150 } } do
		addR(place(Kit.WorkLight(), spot[1], ROOF, spot[2], spot[3]))
	end
	addR(place(Kit.AirUnit(), -31, ROOF, -36))
	addR(place(Kit.AirUnit(), -31, ROOF, -46))
	addR(place(Kit.AirUnit(), -44, ROOF, -51, 90))
	addR(place(Kit.Vent(), -41, ROOF, -35))
	addR(place(Kit.Vent(), -24, ROOF, -29))
	addR(place(Kit.Vent(), -62, ROOF, -30))
	addR(place(Kit.Antenna(), -62, ROOF + 10.8, -56))
	addR(place(Kit.Sandbags(), -52, ROOF, -21.6, 0))
	addR(place(Kit.Sandbags(), -28, ROOF, -21.6, 0))
	addR(place(Kit.Crates(), -40, ROOF, -21.6, 5))
	addR(part("Duct", v(2, 1.6, 14), at(-36.5, ROOF + 0.8, -41), "steel"))

	-- Fire stair: a second way down from both upper levels
	local fire, addF = collect()
	addF(Structure.slab("LandingUpper", -49.5, -71.5, -44, -60, F2, "tread", 0.6))
	addF(Structure.flight({
		x = -26,
		y = F1,
		z = -68.75,
		toward = "-x",
		rise = 14,
		run = 18,
		width = 5.5,
		steps = 14,
		style = "tread",
		railLeft = true,
		railRight = true,
	}))
	addF(Structure.flight({
		x = -44,
		y = F2,
		z = -62.95,
		toward = "+x",
		rise = 14,
		run = 18,
		width = 5.5,
		steps = 14,
		style = "tread",
		railLeft = true,
		railRight = true,
	}))
	addF(Structure.slab("LandingRoof", -26, -65.7, -20, -60, ROOF, "tread", 0.6))
	addF(Structure.rail(-49.5, -71.4, -44, -71.4, F2))
	addF(Structure.rail(-49.4, -71.4, -49.4, -60, F2))
	addF(Structure.rail(-26, -65.6, -20, -65.6, ROOF))
	addF(Structure.rail(-20.1, -65.6, -20.1, -60, ROOF))
	for _, post in
		{ { -49.2, -71.2, F2 }, { -44.3, -71.2, F2 }, { -20.3, -65.4, ROOF }, { -25.7, -65.4, ROOF } }
	do
		addF(detail("Post", v(0.5, post[3], 0.5), at(post[1], post[3] / 2, post[2]), "metalDark"))
	end

	-- Over the exit, so the way down can be found from upstairs.
	addF(detail("ExitLamp", v(1.6, 0.6, 0.5), at(-47, F2 + 9.4, -60.35), "lampWarm", nil, {
		Build.light({ kind = "Point", range = 24, brightness = 1.5, color = "E8C68E" }),
	}))

	return Build.model("PoliceStation", {
		Build.model("Shell", shell),
		Build.model("Facade", face),
		Build.model("GroundFloor", ground),
		Build.model("Stairwell", stairs),
		Build.model("SecondFloor", upper),
		Build.model("Rooftop", roof),
		Build.model("FireStair", fire),
	}, { Kind = "Building", Enterable = true, Floors = 2, Rooftop = true })
end

-- Convenience store -----------------------------------------------------------------------

function Landmarks.store(): Node
	local wall, trim = "cream", "metalDark"
	local shell, add = collect()
	local function side(axis: "x" | "z", line: number, outside: number, openings: { Structure.Opening })
		add(Structure.wall({
			axis = axis,
			from = if axis == "x" then 20 else -31,
			to = if axis == "x" then 52 else -5,
			at = line,
			y = GROUND,
			h = 12,
			style = wall,
			outside = outside,
			trim = trim,
			openings = openings,
		}))
	end
	side("x", -4.5, 1, {
		{ kind = "window", c = 25, w = 8, lo = 1.2, hi = 9.5 },
		{ kind = "door", c = 33.5, w = 7, hi = 9.5 },
		{ kind = "window", c = 42, w = 8, lo = 1.2, hi = 9.5 },
		{ kind = "boarded", c = 49, w = 4, lo = 1.2, hi = 9.5 },
	})
	side("z", 20.5, -1, {
		{ kind = "window", c = -10, w = 8, lo = 1.2, hi = 9.5 },
		{ kind = "window", c = -19.5, w = 8, lo = 1.2, hi = 9.5 },
	})
	side("x", -31.5, -1, { { kind = "door", c = 47.7, w = 5.4, hi = 9 } })
	side("z", 51.5, 1, { { kind = "door", c = -22, w = 5.4, hi = 9 } })
	add(Structure.slab("Floor", 20, -32, 52, -4, GROUND + 0.02, "tileWarm", 0.5))
	add(Structure.slab("Roof", 20, -32, 52, -4, 13.5, "roof"))
	for _, edge in
		{ { 36, -4.4, 32, 0.8 }, { 36, -31.6, 32, 0.8 }, { 20.4, -18, 0.8, 28 }, { 51.6, -18, 0.8, 28 } }
	do
		add(detail("Parapet", v(edge[3], 2, edge[4]), at(edge[1], 14.5, edge[2]), wall))
	end
	add(detail("FasciaS", v(33, 3, 0.7), at(36, 12, -3.9), "brickOchre"))
	add(detail("FasciaW", v(0.7, 3, 29), at(19.9, 12, -18), "brickOchre"))
	add(detail("StripeS", v(33.1, 0.5, 0.8), at(36, 10.7, -3.9), "cream"))
	add(detail("StripeW", v(0.8, 0.5, 29.1), at(19.9, 10.7, -18), "cream"))
	add(
		Build.sign(
			"Name",
			"DAYBREAK MART",
			v(18, 2.2, 0.3),
			at(34, 12.2, -3.45, 180),
			"cream",
			"6A4E2E",
			true,
			Build.light({
				kind = "Surface",
				range = 22,
				brightness = 1.5,
				color = "F0D9AE",
				angle = 140,
				face = "Front",
			})
		)
	)
	add(
		Build.sign(
			"NameWest",
			"DAYBREAK MART",
			v(14, 2, 0.3),
			at(19.45, 12.2, -15, 90),
			"cream",
			"6A4E2E",
			true
		)
	)
	add(Build.sign("Hours", "OPEN 24 H", v(4, 1.2, 0.1), at(29, 8.3, -5.2, 180), "black", "E0B873", true))
	add(detail("Awning", v(14, 1, 3), at(33.5, 10.1, -2.3, 180), "fabricOchre", "Wedge"))

	local inside, addI = collect()
	addI(Structure.wall({
		axis = "z",
		from = -31,
		to = -14,
		at = 44,
		y = GROUND,
		h = 12,
		t = 0.8,
		style = "plasterCool",
		trim = "metal",
		openings = { { kind = "door", c = -18, w = 5.2, hi = 9 } },
	}))
	addI(Structure.wall({
		axis = "x",
		from = 44.4,
		to = 51,
		at = -14,
		y = GROUND,
		h = 12,
		t = 0.8,
		style = "plasterCool",
	}))
	addI(place(Kit.Shelf(12, 1), 27.2, GROUND, -17.5))
	addI(place(Kit.Shelf(12, 4), 35.2, GROUND, -17.5))
	addI(place(Kit.Fridge(6, true), 31, GROUND, -29.6, 180))
	addI(place(Kit.Checkout(), 46.4, GROUND, -10.2, 90))
	addI(detail("CigaretteWall", v(5.6, 4.4, 0.5), at(47.8, GROUND + 6.4, -13.3), "fabricBlue"))
	addI(place(Kit.Crates(), 49.2, GROUND, -27, 0))
	addI(place(Kit.Cabinets(2), 45.4, GROUND, -26, -90))
	addI(place(Kit.Crates(), 23, GROUND, -7.4, 30))
	addI(detail("SpillA", v(3, 0.08, 2), at(31.4, GROUND + 0.05, -10, 30), "paint"))
	addI(detail("SpillB", v(1.4, 0.7, 1), at(32.4, GROUND + 0.35, -12, 50), "cardboard"))
	addI(place(Kit.CeilingLight(true, false, 26), 29, 12.3, -17, 90))
	addI(place(Kit.CeilingLight(true, false, 26), 39.5, 12.3, -12, 90))
	addI(place(Kit.CeilingLight(false), 39.5, 12.3, -24, 90))
	addI(place(Kit.CeilingLight(true, true, 16), 48, 12.3, -23, 0))

	local top, addT = collect()
	addT(place(Kit.AirUnit(), 28, 13.5, -22))
	addT(place(Kit.AirUnit(), 40, 13.5, -14, 90))
	addT(place(Kit.Vent(), 46, 13.5, -26))
	return Build.model("ConvenienceStore", {
		Build.model("Shell", shell),
		Build.model("Interior", inside),
		Build.model("Rooftop", top),
	}, { Kind = "Building", Enterable = true, Floors = 1, Rooftop = false })
end

-- Market arcade ---------------------------------------------------------------------------

-- A covered street between two closed shop rows: open at both ends.
function Landmarks.arcade(): Node
	local x1, x2, z1, z2 = 20, 66, 46, 58
	local middle, length = (x1 + x2) / 2, x2 - x1
	local roof, add = collect()
	add(Structure.slab("Paving", x1, z1, x2, z2, GROUND + 0.06, "tileWarm", 0.4))
	for index = 0, 5 do
		local x = x1 + 0.6 + index * (length - 1.2) / 5
		add(detail("RibBeam", v(0.7, 0.9, 12), at(x, 15.2, 52), "metalDark"))
		add(detail("RibL", v(0.5, 0.5, 6.6), at(x, 17, 49, 0) * Build.pitch(-28), "metalDark"))
		add(detail("RibR", v(0.5, 0.5, 6.6), at(x, 17, 55, 0) * Build.pitch(28), "metalDark"))
	end
	for index, z in { 49, 55 } do
		local panel = detail(
			"Skylight",
			v(length, 0.2, 6.6),
			at(middle, 17.3, z) * Build.pitch(if index == 1 then -28 else 28),
			"glass"
		)
		panel.properties.Transparency = 0.45
		add(panel)
	end
	add(detail("Ridge", v(length, 0.6, 0.6), at(middle, 18.7, 52), "metalDark"))
	for index, x in { 26, 37.5, 49, 60 } do
		add(place(Kit.CeilingLight(index ~= 3, index == 4, 24), x, 14.4, 52, 90))
	end
	for _, hanging in
		{
			{ 31, "TAILOR", "policeNavy", "DADDD8" },
			{ 43, "NOODLES", "brickOchre", "EADFC8" },
			{ 55, "KEYS CUT", "cream", "4A4036" },
		}
	do
		add(
			Build.sign(
				"Hanging",
				hanging[2] :: string,
				v(5.6, 1.5, 0.25),
				at(hanging[1] :: number, 12.6, 52, 90),
				hanging[3],
				hanging[4] :: string,
				true
			)
		)
		add(
			Build.sign(
				"HangingBack",
				hanging[2] :: string,
				v(5.6, 1.5, 0.25),
				at(hanging[1] :: number + 0.25, 12.6, 52, -90),
				hanging[3],
				hanging[4] :: string,
				true
			)
		)
	end
	add(
		Build.sign(
			"NameWest",
			"HOLLIS MARKET",
			v(12, 2.4, 0.4),
			at(x1 - 0.4, 13.2, 52, 90),
			"maroonBoard",
			"EADFC8",
			true,
			Build.light({
				kind = "Surface",
				range = 20,
				brightness = 1.4,
				color = "F0D9AE",
				angle = 140,
				face = "Front",
			})
		)
	)
	add(
		Build.sign(
			"NameEast",
			"HOLLIS MARKET",
			v(12, 2.4, 0.4),
			at(x2 + 0.4, 13.2, 52, -90),
			"maroonBoard",
			"EADFC8",
			true
		)
	)
	add(place(Kit.Crates(), 29, GROUND, 48.2, 10))
	add(place(Kit.Bench(), 46, GROUND, 56.6, 0))
	add(place(Kit.Luggage(), 40, GROUND, 48, 200))
	add(place(Kit.VendingMachine(), 57.4, GROUND, 47.5, 180))
	add(place(Kit.TrashCan(), 24.4, GROUND, 56.6, 0))
	return Build.model(
		"MarketArcade",
		roof,
		{ Kind = "Building", Enterable = true, Floors = 1, Rooftop = false }
	)
end

return Landmarks
