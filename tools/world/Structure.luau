--!strict
--[[
	Architectural pieces: walls with real openings, floors with stairwells, stair flights,
	railings and facade modules. Everything is in studs on the project's 4-stud grid.
]]

local Build = require("./Build")

type Node = Build.Node

local v, at, part, detail, unseen = Build.v, Build.at, Build.part, Build.detail, Build.unseen

local Structure = {}

--[[
	kind: "door" (framed, open), "arch" (plain, open), "window" (glazed), "broken" (no glass,
	too high to walk through), "boarded" (glazed and planked), "closed" (visibly shut door).
]]
export type Opening = { kind: string, c: number, w: number, lo: number?, hi: number }
export type Wall = {
	axis: "x" | "z",
	from: number,
	to: number,
	at: number, -- centre line on the other axis
	y: number,
	h: number,
	t: number?,
	style: any,
	outside: number?, -- which side of the wall is outdoors: 1 or -1
	trim: any?,
	openings: { Opening }?,
}

function Structure.wall(spec: Wall): { Node }
	local list: { Node } = {}
	local thickness = spec.t or 1
	local trim = spec.trim or "metalDark"
	local function size(along: number, height: number, across: number): any
		return if spec.axis == "x" then v(along, height, across) else v(across, height, along)
	end
	local function frame(along: number, y: number, offset: number?): any
		local across = spec.at + (offset or 0)
		return if spec.axis == "x" then at(along, spec.y + y, across) else at(across, spec.y + y, along)
	end
	local function solid(from: number, to: number, lo: number, hi: number)
		if to - from > 0.01 and hi - lo > 0.01 then
			table.insert(
				list,
				part(
					"Wall",
					size(to - from, hi - lo, thickness),
					frame((from + to) / 2, (lo + hi) / 2),
					spec.style
				)
			)
		end
	end

	local openings = table.clone(spec.openings or {})
	table.sort(openings, function(a, b)
		return a.c < b.c
	end)
	local head = 0
	for _, opening in openings do
		head = math.max(head, opening.hi)
	end
	if head == 0 then
		solid(spec.from, spec.to, 0, spec.h)
		return list
	end
	solid(spec.from, spec.to, head, spec.h) -- one lintel over every opening
	local cursor = spec.from
	local out = spec.outside or 1
	for _, opening in openings do
		local left, right = opening.c - opening.w / 2, opening.c + opening.w / 2
		local lo, hi = opening.lo or 0, opening.hi
		assert(left >= cursor - 0.01, "openings overlap")
		solid(cursor, left, 0, head)
		solid(left, right, 0, lo)
		solid(left, right, hi, head)
		cursor = right
		local kind, deep = opening.kind, thickness + 0.3
		if kind ~= "arch" then
			table.insert(
				list,
				detail("Head", size(opening.w + 0.8, 0.45, deep), frame(opening.c, hi + 0.1), trim)
			)
		end
		if kind == "door" or kind == "closed" then
			for _, side in { left - 0.1, right + 0.1 } do
				table.insert(list, detail("Jamb", size(0.4, hi, deep), frame(side, hi / 2), trim))
			end
		end
		if kind == "closed" then
			table.insert(list, part("Leaf", size(opening.w, hi, 0.35), frame(opening.c, hi / 2), "metal"))
			table.insert(list, detail("Seam", size(0.12, hi, 0.42), frame(opening.c, hi / 2), "black"))
		elseif kind == "window" or kind == "boarded" then
			local pane = part(
				"Glass",
				size(opening.w, hi - lo, 0.2),
				frame(opening.c, (lo + hi) / 2),
				"glass",
				{ glass = true }
			)
			table.insert(list, pane)
			table.insert(
				list,
				detail("Mullion", size(0.25, hi - lo, 0.4), frame(opening.c, (lo + hi) / 2), trim)
			)
		end
		if lo > 0 then
			table.insert(
				list,
				detail("Sill", size(opening.w + 0.8, 0.35, deep + 0.3), frame(opening.c, lo - 0.1), "curb")
			)
		end
		if kind == "boarded" then
			for index = 0, 2 do
				local y = lo + (hi - lo) * (0.2 + 0.3 * index)
				table.insert(
					list,
					detail(
						"Plank",
						size(opening.w + 1, 0.9, 0.25),
						frame(opening.c, y, out * (thickness / 2 + 0.15))
							* (
								if spec.axis == "x"
									then Build.roll(index * 3 - 4)
									else Build.pitch(index * 3 - 4)
							),
						"plank"
					)
				)
			end
		end
	end
	solid(cursor, spec.to, 0, head)
	return list
end

-- A floor from x1,z1 to x2,z2 whose walkable top is at y.
function Structure.slab(
	name: string,
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	y: number,
	style: any,
	thickness: number?
): Node
	local t = thickness or 1
	return part(name, v(x2 - x1, t, z2 - z1), at((x1 + x2) / 2, y - t / 2, (z1 + z2) / 2), style)
end

export type Flight = {
	x: number, -- bottom edge, centre
	y: number,
	z: number,
	toward: "+x" | "-x" | "+z" | "-z",
	rise: number,
	run: number,
	width: number,
	steps: number,
	style: any,
	railLeft: boolean?,
	railRight: boolean?,
}

local YAW = { ["-z"] = 0, ["+z"] = 180, ["-x"] = 90, ["+x"] = -90 }

--[[
	Steps are only seen; bodies walk on one smooth ramp through the step edges, so a rig
	cannot catch on a step. The ramp is unseen because it coincides with the visible steps.
]]
function Structure.flight(spec: Flight): { Node }
	local list: { Node } = {}
	local base = at(spec.x, spec.y, spec.z, YAW[spec.toward])
	local slope = math.atan2(spec.rise, spec.run)
	local length = math.sqrt(spec.rise ^ 2 + spec.run ^ 2)
	-- Local frame: -Z is up the stairs.
	local along = base * at(0, spec.rise / 2, -spec.run / 2) * Build.pitch(math.deg(slope))
	table.insert(list, unseen("Ramp", v(spec.width, 0.6, length + 0.2), along * at(0, -0.3, 0), true))
	table.insert(list, detail("Stringer", v(spec.width, 0.5, length), along * at(0, -1.15, 0), spec.style))
	local rise, run = spec.rise / spec.steps, spec.run / spec.steps
	for index = 1, spec.steps do
		table.insert(
			list,
			detail(
				"Step",
				v(spec.width, rise, run + 0.05),
				base * at(0, (index - 0.5) * rise, -(index - 0.5) * run),
				spec.style
			)
		)
	end
	for side, wanted in { [-1] = spec.railLeft, [1] = spec.railRight } do
		if wanted then
			local x = side * (spec.width / 2 - 0.1)
			table.insert(
				list,
				part(
					"Rail",
					v(0.2, 3.4, length),
					along * at(x, 1.7, 0),
					"steel",
					{ transparency = 0.7, shadow = false }
				)
			)
			list[#list].properties.CanQuery = false
			table.insert(list, detail("Handrail", v(0.35, 0.25, length), along * at(x, 3.4, 0), "metalDark"))
		end
	end
	return list
end

-- A level railing. It stops bodies, not shots or sight.
function Structure.rail(x1: number, z1: number, x2: number, z2: number, y: number): { Node }
	local length = math.max(math.abs(x2 - x1), math.abs(z2 - z1))
	local alongX = math.abs(x2 - x1) > math.abs(z2 - z1)
	local function size(height: number, across: number): any
		return if alongX then v(length, height, across) else v(across, height, length)
	end
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local panel =
		part("Rail", size(3.5, 0.2), at(cx, y + 1.75, cz), "steel", { transparency = 0.7, shadow = false })
	panel.properties.CanQuery = false
	return {
		panel,
		detail("Handrail", size(0.25, 0.35), at(cx, y + 3.55, cz), "metalDark"),
		detail("Footrail", size(0.25, 0.3), at(cx, y + 0.3, cz), "metalDark"),
	}
end

-- Facades --------------------------------------------------------------------------------

export type Face = {
	width: number,
	floors: number, -- above the ground floor
	bays: number,
	wall: any,
	trim: any,
	ground: { string }, -- one module per bay, repeated: shutter, lit, dark, door, garage, blank
	sign: { text: string, board: any, ink: string, lit: boolean?, w: number? }?,
	awning: any?,
	balconies: boolean?,
	pilasters: boolean?,
	lit: number?, -- every n-th window still has a light on; nil for none
	plain: boolean?, -- distant sides: window bands instead of single windows
	groundHeight: number?,
	floorHeight: number?,
}

-- One side of a building, on the plane z = 0 and facing -Z.
function Structure.face(spec: Face): { Node }
	local list: { Node } = {}
	local function add(node: Node)
		table.insert(list, node)
	end
	local ground, story = spec.groundHeight or 12, spec.floorHeight or 11
	local height = ground + story * spec.floors
	local bay = spec.width / spec.bays
	local function centre(index: number): number
		return -spec.width / 2 + (index - 0.5) * bay
	end

	add(detail("Belt", v(spec.width, 0.9, 0.7), at(0, ground - 0.3, -0.3), spec.trim))
	add(detail("Cornice", v(spec.width + 0.8, 1.1, 1.3), at(0, height - 0.4, -0.45), spec.trim))
	if spec.pilasters then
		for index = 0, spec.bays do
			local x = math.clamp(-spec.width / 2 + index * bay, -spec.width / 2 + 0.6, spec.width / 2 - 0.6)
			add(detail("Pilaster", v(1.2, height, 0.6), at(x, height / 2, -0.25), spec.trim))
		end
	end

	for floor = 1, spec.floors do
		local y = ground + (floor - 1) * story + story / 2 + 0.3
		if spec.plain then
			add(detail("WindowBand", v(spec.width - 3, 5, 0.2), at(0, y, -0.05), "windowDark"))
			continue
		end
		add(detail("SillBand", v(spec.width - 1.5, 0.4, 0.7), at(0, y - 3.1, -0.3), spec.trim))
		add(detail("HeadBand", v(spec.width - 1.5, 0.3, 0.45), at(0, y + 3, -0.2), spec.trim))
		for index = 1, spec.bays do
			local x = centre(index)
			local lit = spec.lit and (index * 5 + floor * 3) % spec.lit == 0
			local style = if lit
				then (if (index + floor) % 3 == 0 then "windowCool" else "windowWarm")
				else (if (index + floor * 2) % 4 == 0 then "windowDim" else "windowDark")
			add(detail("Window", v(math.min(bay * 0.55, 6.5), 5.7, 0.25), at(x, y, -0.08), style))
			add(detail("Mullion", v(0.25, 5.7, 0.4), at(x, y, -0.12), "metalDark"))
			if spec.balconies and index % 2 == 1 then
				add(detail("Balcony", v(bay * 0.8, 0.5, 3.2), at(x, y - 3.2, -1.6), "concreteDark", nil))
				add(detail("BalconyRail", v(bay * 0.8, 2.6, 0.15), at(x, y - 1.7, -3.1), "metalDark", nil))
			elseif not lit and (index * 7 + floor) % 6 == 0 then
				add(detail("Cooler", v(2.2, 1.6, 1.4), at(x, y - 2, -0.8), "steel"))
			end
		end
	end

	local open = bay - 2.4
	for index = 1, spec.bays do
		local x = centre(index)
		local kind = spec.ground[(index - 1) % #spec.ground + 1]
		if kind == "shutter" or kind == "garage" then
			local top = if kind == "garage" then 10 else 8.6
			add(detail("Shutter", v(open, top, 0.3), at(x, top / 2, -0.1), "shutter"))
			for rib = 1, 4 do
				add(detail("Rib", v(open, 0.16, 0.15), at(x, rib * top / 5, -0.3), "metalDark"))
			end
			add(detail("Housing", v(open + 0.6, 1.1, 1.1), at(x, top + 0.4, -0.4), "metal"))
		elseif kind == "lit" then
			local pane = detail("ShopWindow", v(open, 7.4, 0.2), at(x, 4.9, -0.08), "windowCool")
			table.insert(
				pane.children,
				Build.light({
					kind = "Surface",
					range = 20,
					brightness = 1.5,
					color = "C9DCDA",
					angle = 130,
					face = "Front",
				})
			)
			add(pane)
			add(detail("Sill", v(open + 0.4, 1.2, 0.5), at(x, 0.6, -0.2), spec.trim))
			for _, offset in { -open / 6, open / 6 } do
				add(detail("Mullion", v(0.3, 7.4, 0.45), at(x + offset, 4.9, -0.12), "metalDark"))
			end
			add(detail("Display", v(open * 0.8, 2.2, 0.12), at(x, 2.5, -0.2), "black"))
		elseif kind == "dark" then
			add(detail("ShopWindow", v(open, 7.4, 0.2), at(x, 4.9, -0.08), "windowDark"))
			add(detail("Sill", v(open + 0.4, 1.2, 0.5), at(x, 0.6, -0.2), spec.trim))
			add(detail("PlankA", v(open, 0.9, 0.25), at(x, 3.6, -0.35) * Build.roll(4), "plank"))
			add(detail("PlankB", v(open, 0.9, 0.25), at(x, 6.2, -0.35) * Build.roll(-3), "plank"))
		elseif kind == "door" then
			add(detail("Frame", v(5.4, 9, 0.5), at(x, 4.5, -0.1), spec.trim))
			add(detail("Door", v(4.2, 8.2, 0.3), at(x, 4.1, -0.3), "metal"))
			add(detail("Seam", v(0.12, 8.2, 0.1), at(x, 4.1, -0.47), "black"))
			add(detail("Notice", v(1.4, 1.8, 0.06), at(x + 1, 5.4, -0.48), "paint"))
			add(detail("Step", v(6, 0.4, 1.6), at(x, 0.2, -0.8), "curb"))
		end
	end

	local sign = spec.sign
	if sign then
		add(
			Build.sign(
				"Sign",
				sign.text,
				v(sign.w or spec.width * 0.7, 2.2, 0.35),
				at(0, ground - 1.9, -0.75),
				sign.board,
				sign.ink,
				sign.lit
			)
		)
	end
	if spec.awning then
		add(detail("Awning", v(spec.width - 1.5, 1.3, 3.4), at(0, ground - 4, -1.9), spec.awning, "Wedge"))
	end
	return list
end

export type Shell = {
	name: string,
	x: number, -- centre
	z: number,
	width: number, -- along X
	depth: number, -- along Z
	wall: any,
	-- Faces by the direction they look; missing sides are plain wall.
	faces: { [string]: Face },
	roof: { Node }?,
	attributes: { [string]: any }?,
}

-- A closed building: one solid box dressed with faces. Every door on it is visibly shut.
function Structure.shell(spec: Shell): Node
	local height = 0
	for _, face in spec.faces do
		height = math.max(height, (face.groundHeight or 12) + (face.floorHeight or 11) * face.floors)
	end
	local children: { Node } = {
		part("Core", v(spec.width, height, spec.depth), at(spec.x, height / 2, spec.z), spec.wall),
		detail("Roof", v(spec.width - 1.6, 0.3, spec.depth - 1.6), at(spec.x, height + 0.1, spec.z), "roof"),
	}
	local frames = {
		north = at(spec.x, 0, spec.z - spec.depth / 2),
		south = at(spec.x, 0, spec.z + spec.depth / 2, 180),
		west = at(spec.x - spec.width / 2, 0, spec.z, 90),
		east = at(spec.x + spec.width / 2, 0, spec.z, -90),
	}
	for _, side in { "north", "south", "west", "east" } do
		local face = spec.faces[side]
		if face then
			for _, node in Structure.face(face) do
				table.insert(children, Build.placeAt(node, frames[side]))
			end
		end
	end
	for _, node in spec.roof or {} do
		table.insert(children, Build.place(node, spec.x, height + 0.2, spec.z))
	end
	local attributes: { [string]: any } = { Kind = "Building", Enterable = false }
	for key, value in spec.attributes or {} do
		attributes[key] = value
	end
	return Build.model(spec.name, children, attributes)
end

return Structure
