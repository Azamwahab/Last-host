--!strict
--[[
	Reusable models: vehicles, street furniture, barriers, interior and rooftop pieces.
	Each is built around its bottom centre, faces -Z and is made of native parts, so it can
	be placed by hand now and by a generator later. Solids are kept to a few plain boxes.

	Status of every piece: native placeholder. It is meant to be replaced by an approved
	mesh with the same name, footprint and pivot.
]]

local Build = require("./Build")

type Node = Build.Node
type Style = Build.Style

local v, at, part, detail, pole = Build.v, Build.at, Build.part, Build.detail, Build.pole

local Kit = {}

local PAINT: { [string]: Style } = {
	silver = { color = "7F868A", material = "SmoothPlastic" },
	graphite = { color = "3D4347", material = "SmoothPlastic" },
	maroon = { color = "5C3A38", material = "SmoothPlastic" },
	sand = { color = "8B8069", material = "SmoothPlastic" },
	navy = { color = "34475B", material = "SmoothPlastic" },
	cream = { color = "AFA999", material = "SmoothPlastic" },
	moss = { color = "56614F", material = "SmoothPlastic" },
	white = { color = "B9BDBA", material = "SmoothPlastic" },
}
local TAIL: Style = { color = "6B332E", material = "SmoothPlastic" }
local TINT: Style = { color = "20292F", material = "Glass" }

local function kit(name: string, children: { Node }, attributes: { [string]: any }?): Node
	local set = attributes or {}
	set.Kit = name
	return Build.model(name, children, set)
end

local function append(list: { Node }, extra: { Node }): { Node }
	for _, node in extra do
		table.insert(list, node)
	end
	return list
end

-- Keeps routes on the ground: infected must not plan a path across a roof or a bonnet.
function Kit.keepOff(size: any, frame: any): Node
	local node = Build.unseen("KeepOff", size, frame, false)
	node.properties.CanCollide = false
	table.insert(
		node.children,
		Build.object("PathfindingModifier", "Modifier", { Label = "KeepOff", PassThrough = false })
	)
	return node
end

local function wheels(width: number, front: number, back: number, diameter: number): { Node }
	local list = {}
	for _, z in { front, back } do
		-- One axle-wide cylinder reads as two wheels under the body.
		table.insert(
			list,
			detail(
				"Wheels",
				v(width + 0.15, diameter, diameter),
				at(0, diameter / 2, z),
				"rubber",
				"Cylinder"
			)
		)
		table.insert(
			list,
			detail(
				"Hubs",
				v(width + 0.25, diameter * 0.5, diameter * 0.5),
				at(0, diameter / 2, z),
				"steel",
				"Cylinder"
			)
		)
	end
	return list
end

-- Vehicles -------------------------------------------------------------------------------

function Kit.Sedan(paint: string?): Node
	local body = PAINT[paint or "silver"]
	return kit(
		"Sedan",
		append({
			part("Body", v(7, 1.9, 17), at(0, 1.95, 0), body),
			part("Cabin", v(6, 1.8, 6.4), at(0, 3.8, 1), TINT),
			detail("Windscreen", v(6, 1.8, 2.8), at(0, 3.8, -3.6), TINT, "Wedge"),
			detail("RearScreen", v(6, 1.8, 2.4), at(0, 3.8, 5.4, 180), TINT, "Wedge"),
			detail("Roof", v(6.15, 0.3, 6.2), at(0, 4.82, 1), body),
			detail("Pillars", v(6.1, 1.8, 0.35), at(0, 3.8, 0.8), body),
			detail("Bonnet", v(6.6, 0.35, 4.6), at(0, 3.05, -6), body, "Wedge"),
			detail("Sill", v(7.1, 0.35, 11), at(0, 1.05, 0), "black"),
			detail("FrontBumper", v(7.15, 0.8, 0.7), at(0, 1.35, -8.45), "metalDark"),
			detail("RearBumper", v(7.15, 0.8, 0.7), at(0, 1.35, 8.45), "metalDark"),
			detail("Grille", v(3, 0.5, 0.2), at(0, 2.2, -8.5), "black"),
			detail("HeadlampL", v(1.4, 0.5, 0.2), at(-2.6, 2.3, -8.5), "white"),
			detail("HeadlampR", v(1.4, 0.5, 0.2), at(2.6, 2.3, -8.5), "white"),
			detail("TailL", v(1.3, 0.45, 0.2), at(-2.7, 2.4, 8.5), TAIL),
			detail("TailR", v(1.3, 0.45, 0.2), at(2.7, 2.4, 8.5), TAIL),
			detail("Mirrors", v(7.9, 0.4, 0.4), at(0, 3.1, -2.6), body),
			Kit.keepOff(v(7, 6, 17), at(0, 4, 0)),
		}, wheels(7, -5.4, 5.4, 2.3)),
		{ Kind = "Vehicle" }
	)
end

function Kit.PatrolCar(): Node
	local node = Kit.Sedan("navy")
	node.name = "PatrolCar"
	node.attributes = { Kit = "PatrolCar", Kind = "Vehicle" }
	return Build.model(
		"PatrolCar",
		append(node.children, {
			detail("DoorPanels", v(7.08, 1.5, 6.6), at(0, 2.05, 0.8), PAINT.white),
			detail("LightBar", v(4.6, 0.25, 1.1), at(0, 5.1, 0.6), "black"),
			detail(
				"LampL",
				v(1.8, 0.4, 0.9),
				at(-1.3, 5.35, 0.6),
				{ color = "4A6A96", material = "SmoothPlastic" }
			),
			detail(
				"LampR",
				v(1.8, 0.4, 0.9),
				at(1.3, 5.35, 0.6),
				{ color = "7C423B", material = "SmoothPlastic" }
			),
			detail("PushBar", v(4.4, 1.6, 0.25), at(0, 1.9, -9), "metalDark"),
			Build.sign("MarkL", "PATROL", v(4.6, 0.9, 0.06), at(-3.58, 2.2, 0.8, 90), PAINT.white, "2B3A4B"),
			Build.sign("MarkR", "PATROL", v(4.6, 0.9, 0.06), at(3.58, 2.2, 0.8, -90), PAINT.white, "2B3A4B"),
		}),
		node.attributes
	)
end

-- open leaves the rear doors swung out.
function Kit.Van(paint: string?, name: string?, stripe: string?, open: boolean?): Node
	local body = PAINT[paint or "cream"]
	local children = append({
		part("Body", v(7.6, 6, 13), at(0, 4.3, 2.8), body),
		part("Nose", v(7.4, 2.6, 5), at(0, 2.6, -6.2), body),
		detail("Cab", v(7.3, 3.2, 1.4), at(0, 5.5, -4.4), body),
		detail("Windscreen", v(6.9, 3, 2.6), at(0, 5.4, -6), TINT, "Wedge"),
		detail("SideGlass", v(7.7, 1.7, 2.2), at(0, 5.6, -2.2), TINT),
		detail("Sill", v(7.7, 0.4, 17), at(0, 1.4, 0), "black"),
		detail("Bumper", v(7.6, 0.9, 0.6), at(0, 1.6, -8.8), "metalDark"),
		detail("Grille", v(4, 0.8, 0.2), at(0, 2.9, -8.75), "black"),
		detail("HeadlampL", v(1.2, 0.7, 0.2), at(-2.8, 3, -8.75), "white"),
		detail("HeadlampR", v(1.2, 0.7, 0.2), at(2.8, 3, -8.75), "white"),
		detail("RearSeam", v(0.15, 5, 0.1), at(0, 4.4, 9.33), "black"),
		detail("TailL", v(0.6, 1.4, 0.15), at(-3.4, 3.6, 9.33), TAIL),
		detail("TailR", v(0.6, 1.4, 0.15), at(3.4, 3.6, 9.33), TAIL),
		detail("RoofRack", v(5.6, 0.3, 8), at(0, 7.5, 3), "metalDark"),
		Kit.keepOff(v(7.6, 8, 18), at(0, 5, 0)),
	}, wheels(7.6, -5.8, 6, 2.6))
	if stripe then
		table.insert(
			children,
			detail(
				"Stripe",
				v(7.68, 0.7, 12.8),
				at(0, 3.7, 2.8),
				{ color = stripe, material = "SmoothPlastic" }
			)
		)
	end
	if name then
		local ink = if stripe then stripe else "3A3F42"
		table.insert(children, Build.sign("MarkL", name, v(6.4, 1.3, 0.06), at(-3.86, 5.4, 4, 90), body, ink))
		table.insert(children, Build.sign("MarkR", name, v(6.4, 1.3, 0.06), at(3.86, 5.4, 4, -90), body, ink))
	end
	if open then
		append(children, {
			detail("DoorL", v(0.2, 5.4, 3.6), at(-3.9, 4.3, 11.1, 14), body),
			detail("DoorR", v(0.2, 5.4, 3.6), at(3.9, 4.3, 11.1, -14), body),
			detail("Hold", v(6.6, 5.2, 0.1), at(0, 4.4, 9.36), "black"),
		})
	end
	return kit("Van", children, { Kind = "Vehicle" })
end

function Kit.Bus(): Node
	local body: Style = { color = "5C6E5E", material = "SmoothPlastic" }
	local children = append({
		part("Lower", v(8.6, 4, 38), at(0, 3.2, 0), body),
		part("Upper", v(8.5, 3.4, 37.6), at(0, 6.9, 0), TINT),
		part("Roof", v(8.6, 0.9, 38), at(0, 9, 0), body),
		detail("Stripe", v(8.7, 0.8, 38.1), at(0, 4.7, 0), "cream"),
		detail("Skirt", v(8.7, 0.5, 34), at(0, 1.3, 0), "black"),
		detail("Bumper", v(8.8, 1, 0.6), at(0, 1.7, -19), "metalDark"),
		detail("HeadlampL", v(1.3, 0.8, 0.2), at(-3.1, 2.9, -19.1), "white"),
		detail("HeadlampR", v(1.3, 0.8, 0.2), at(3.1, 2.9, -19.1), "white"),
		detail("Cooler", v(5.4, 0.9, 7), at(0, 9.8, 6), "steel"),
		detail("DoorFront", v(0.15, 6, 3.6), at(4.32, 4.6, -13.6), "black"),
		detail("DoorMiddle", v(0.15, 6, 4.4), at(4.32, 4.6, 2), "black"),
		Build.sign("Route", "07  RIVERSIDE", v(6, 1, 0.1), at(0, 8.3, -18.95), "black", "D8B36A", true),
		Kit.keepOff(v(8.6, 8, 38), at(0, 7, 0)),
	}, wheels(8.6, -12.5, 11.5, 3))
	for index = 0, 6 do
		-- One slab through the glass gives the pillar on both sides.
		table.insert(children, detail("Pillar", v(8.62, 3.4, 0.45), at(0, 6.9, -17 + index * 5.7), body))
	end
	return kit("Bus", children, { Kind = "Vehicle" })
end

function Kit.BoxTruck(): Node
	local cab: Style = { color = "6A5A48", material = "SmoothPlastic" }
	return kit(
		"BoxTruck",
		append({
			part("Box", v(8.4, 8.4, 17), at(0, 6.4, 4), "steel"),
			part("Cab", v(8, 5.8, 6), at(0, 4.7, -8), cab),
			detail("Windscreen", v(7.2, 2.2, 0.2), at(0, 6, -11.05), TINT),
			detail("SideGlass", v(8.1, 1.8, 2.6), at(0, 6.1, -8.4), TINT),
			detail("Chassis", v(6, 0.8, 24), at(0, 1.8, 1), "black"),
			detail("Bumper", v(8, 1, 0.6), at(0, 1.9, -11.2), "metalDark"),
			detail("RibA", v(8.55, 8.4, 0.25), at(0, 6.4, 0), "shutter"),
			detail("RibB", v(8.55, 8.4, 0.25), at(0, 6.4, 4), "shutter"),
			detail("RibC", v(8.55, 8.4, 0.25), at(0, 6.4, 8), "shutter"),
			Kit.keepOff(v(8.4, 6, 24), at(0, 11, 0.5)),
		}, wheels(8, -7.5, 8, 3)),
		{ Kind = "Vehicle" }
	)
end

-- Street ---------------------------------------------------------------------------------

-- The arm reaches over the road along -Z.
function Kit.Streetlight(working: boolean?, shadows: boolean?): Node
	local on = working ~= false
	local lamp = detail("Lamp", v(1, 0.12, 2.3), at(0, 17.62, -6.4), if on then "lampWarm" else "lampOff")
	if on then
		table.insert(
			lamp.children,
			Build.light({
				kind = "Spot",
				range = 42,
				brightness = 2.6,
				color = "F2C98A",
				angle = 118,
				face = "Bottom",
				shadows = shadows,
			})
		)
	end
	return kit("Streetlight", {
		pole("Pole", 0.6, 17.6, at(0, 8.8, 0), "metalDark"),
		detail("Base", v(1.3, 1.6, 1.3), at(0, 0.8, 0), "metalDark"),
		detail("Arm", v(0.35, 0.35, 6.4), at(0, 17.6, -3), "metalDark"),
		detail("Brace", v(0.2, 0.2, 3), at(0, 16.8, -1.2), "metalDark"),
		detail("Head", v(1.3, 0.4, 2.8), at(0, 17.85, -6.4), "metalDark"),
		lamp,
	}, { Kind = "Light" })
end

function Kit.TrafficLight(): Node
	local children = {
		pole("Pole", 0.55, 15, at(0, 7.5, 0), "metalDark"),
		detail("Arm", v(0.35, 0.35, 11), at(0, 14.8, -5.4), "metalDark"),
		detail("Control", v(1.5, 2.6, 1.1), at(0, 4, 0.7), "utility"),
	}
	for _, z in { -5, -10 } do
		append(children, {
			detail("Housing", v(1.1, 3.2, 1.1), at(0, 13.6, z), "black"),
			detail(
				"Red",
				v(0.12, 0.75, 0.75),
				at(0.58, 14.5, z),
				{ color = "4A2B29", material = "SmoothPlastic" },
				"Cylinder"
			),
			-- Only the caution lamp still has power.
			detail(
				"Amber",
				v(0.12, 0.75, 0.75),
				at(0.58, 13.6, z),
				{ color = "A87B34", material = "Neon" },
				"Cylinder"
			),
			detail(
				"Green",
				v(0.12, 0.75, 0.75),
				at(0.58, 12.7, z),
				{ color = "2C3F35", material = "SmoothPlastic" },
				"Cylinder"
			),
		})
	end
	return kit("TrafficLight", children, { Kind = "Street" })
end

function Kit.UtilityPole(): Node
	return kit("UtilityPole", {
		pole("Pole", 0.9, 26, at(0, 13, 0), "wood"),
		detail("CrossarmA", v(7, 0.4, 0.4), at(0, 24.5, 0), "wood"),
		detail("CrossarmB", v(5, 0.4, 0.4), at(0, 22.6, 0), "wood"),
		pole("Transformer", 1.8, 3, at(0, 20.4, -1.4), "steel", { detail = true }),
		detail("Meter", v(1, 1.8, 0.6), at(0, 5, -0.7), "utility"),
	}, { Kind = "Street" })
end

function Kit.Cabinet(): Node
	return kit("Cabinet", {
		part("Case", v(3.2, 4.6, 1.8), at(0, 2.5, 0), "utility"),
		detail("Cap", v(3.5, 0.3, 2.1), at(0, 4.95, 0), "metalDark"),
		detail("Seam", v(0.1, 3.8, 0.05), at(0, 2.5, -0.92), "metalDark"),
		detail("Notice", v(0.9, 0.9, 0.05), at(0.9, 3.4, -0.93), "paintOchre"),
	}, { Kind = "Street" })
end

function Kit.TrashCan(): Node
	return kit("TrashCan", {
		pole("Bin", 1.8, 2.8, at(0, 1.4, 0), "metalDark"),
		pole("Lid", 2, 0.35, at(0, 2.95, 0), "steel", { detail = true }),
		detail("Bag", v(1.5, 1.2, 1.4), at(1.6, 0.6, 0.4, 25), "black", "Ball"),
	}, { Kind = "Street" })
end

function Kit.Dumpster(color: string?): Node
	local body: Style = { color = color or "4B5B50", material = "Metal" }
	return kit("Dumpster", {
		part("Bin", v(7, 4, 4), at(0, 2.5, 0), body),
		detail("Lid", v(7.2, 0.3, 4.3), at(0, 4.65, 0.1), "metalDark"),
		detail("RibA", v(0.3, 3.8, 4.15), at(-2, 2.5, 0), body),
		detail("RibB", v(0.3, 3.8, 4.15), at(2, 2.5, 0), body),
		detail("Feet", v(6.4, 0.5, 3.4), at(0, 0.25, 0), "black"),
		detail("Bag", v(2.2, 1.8, 2), at(4.6, 0.9, -0.6, 20), "black", "Ball"),
	}, { Kind = "Street" })
end

function Kit.Bench(): Node
	return kit("Bench", {
		part("Seat", v(6, 0.4, 1.7), at(0, 1.6, 0), "plank"),
		detail("Back", v(6, 1.4, 0.3), at(0, 2.7, 0.8), "plank"),
		detail("LegA", v(0.4, 1.5, 1.6), at(-2.4, 0.75, 0), "metalDark"),
		detail("LegB", v(0.4, 1.5, 1.6), at(2.4, 0.75, 0), "metalDark"),
	}, { Kind = "Street" })
end

function Kit.Hydrant(): Node
	return kit("Hydrant", {
		pole("Body", 0.9, 2.1, at(0, 1.05, 0), "paintOchre"),
		detail("Cap", v(1, 0.7, 1), at(0, 2.2, 0), "paintOchre", "Ball"),
		detail("Outlets", v(1.7, 0.5, 0.5), at(0, 1.4, 0), "steel", "Cylinder"),
	}, { Kind = "Street" })
end

function Kit.VendingMachine(tone: string?): Node
	local face =
		detail("Panel", v(3, 4.4, 0.1), at(0, 4, -1.36), { color = tone or "9FB7B9", material = "Neon" })
	table.insert(
		face.children,
		Build.light({
			kind = "Surface",
			range = 14,
			brightness = 1.2,
			color = "C2D9DB",
			angle = 120,
			face = "Front",
		})
	)
	return kit("VendingMachine", {
		part("Case", v(3.8, 7, 2.6), at(0, 3.5, 0), PAINT.graphite),
		face,
		detail("RowA", v(3, 0.14, 0.14), at(0, 5, -1.42), "black"),
		detail("RowB", v(3, 0.14, 0.14), at(0, 3.7, -1.42), "black"),
		detail("Slot", v(2.4, 0.6, 0.1), at(0, 1.1, -1.36), "black"),
	}, { Kind = "Street" })
end

function Kit.BusStop(): Node
	local children = {
		part("Back", v(12, 6.5, 0.25), at(0, 4.6, 1.9), "glass", { glass = true }),
		detail("Roof", v(13, 0.4, 5), at(0, 8.6, 0), "metalDark"),
		detail("PostA", v(0.3, 8.4, 0.3), at(-6, 4.2, 1.9), "metalDark"),
		detail("PostB", v(0.3, 8.4, 0.3), at(6, 4.2, 1.9), "metalDark"),
		part("Seat", v(8, 0.4, 1.4), at(-1, 1.7, 0.9), "steel"),
		detail("SeatLeg", v(0.4, 1.6, 1), at(-1, 0.8, 0.9), "metalDark"),
		detail("Strip", v(10, 0.12, 0.5), at(0, 8.35, 0), "lampCool", nil, {
			Build.light({
				kind = "Surface",
				range = 16,
				brightness = 1.4,
				color = "C2D9DB",
				angle = 130,
				face = "Bottom",
			}),
		}),
	}
	table.insert(
		children,
		Build.sign("Name", "MERCER ST", v(5, 1.1, 0.12), at(0, 9.3, -2.3), "policeNavy", "DADDD8", true)
	)
	return kit("BusStop", children, { Kind = "Street" })
end

function Kit.StreetName(first: string, second: string): Node
	return kit("StreetName", {
		pole("Pole", 0.3, 10, at(0, 5, 0), "steel", { detail = true }),
		Build.sign("First", first, v(4.6, 1, 0.12), at(0, 9.4, 0), "policeNavy", "DADDD8"),
		Build.sign("Second", second, v(4.6, 1, 0.12), at(0, 8.2, 0, 90), "policeNavy", "DADDD8"),
	}, { Kind = "Street" })
end

function Kit.Planter(): Node
	return kit("Planter", {
		part("Box", v(6, 2, 2.4), at(0, 1, 0), "concrete"),
		detail("Hedge", v(5.4, 1.6, 1.8), at(0, 2.6, 0), "decay"),
	}, { Kind = "Street" })
end

function Kit.Kiosk(): Node
	return kit("Kiosk", {
		part("Case", v(8, 8, 5), at(0, 4, 0), PAINT.moss),
		detail("Shutter", v(6.4, 4, 0.2), at(0, 4.6, -2.55), "shutter"),
		detail("Ledge", v(7, 0.3, 1.2), at(0, 2.5, -3), "steel"),
		detail("Canopy", v(9, 0.4, 7.4), at(0, 8.2, -0.8), "metalDark"),
		Build.sign("Name", "NEWS & TOBACCO", v(7, 1, 0.12), at(0, 7.4, -2.6), "cream", "4A4036"),
	}, { Kind = "Street" })
end

-- Barriers -------------------------------------------------------------------------------

function Kit.JerseyBarrier(): Node
	return kit("JerseyBarrier", {
		part("Wall", v(8, 2.4, 1), at(0, 1.8, 0), "concrete"),
		detail("Foot", v(8, 0.9, 2.2), at(0, 0.45, 0), "concrete"),
		detail("Band", v(8.04, 0.4, 1.04), at(0, 2.3, 0), "paintOchre"),
	}, { Kind = "Barrier" })
end

function Kit.PoliceBarrier(): Node
	return kit("PoliceBarrier", {
		part("Board", v(7, 1, 0.3), at(0, 3, 0), PAINT.cream),
		detail("Stripe", v(7.02, 0.4, 0.34), at(0, 3, 0), "policeNavy"),
		detail("LegA", v(0.3, 3.4, 2), at(-2.9, 1.7, 0), "metalDark"),
		detail("LegB", v(0.3, 3.4, 2), at(2.9, 1.7, 0), "metalDark"),
	}, { Kind = "Barrier" })
end

function Kit.Sandbags(): Node
	return kit("Sandbags", {
		part("RowA", v(9, 1.2, 2.2), at(0, 0.6, 0), "sandbag"),
		part("RowB", v(8.4, 1.1, 1.8), at(0.2, 1.7, 0), "sandbag"),
		detail("RowC", v(6.6, 0.9, 1.5), at(-0.5, 2.65, 0), "sandbag"),
		detail("SeamA", v(0.15, 1.24, 2.26), at(-2.4, 0.6, 0), "utility"),
		detail("SeamB", v(0.15, 1.24, 2.26), at(1.4, 0.6, 0), "utility"),
		detail("SeamC", v(0.15, 1.14, 1.86), at(-0.6, 1.7, 0), "utility"),
	}, { Kind = "Barrier" })
end

function Kit.Container(color: string?): Node
	local body: Style = { color = color or "4F5F66", material = "CorrodedMetal" }
	local children = {
		part("Box", v(22, 9, 8), at(0, 4.5, 0), body),
		detail("Doors", v(0.2, 8.2, 7.4), at(11.05, 4.5, 0), "metalDark"),
	}
	for index = 0, 6 do
		table.insert(children, detail("Rib", v(0.5, 8.4, 8.25), at(-9.6 + index * 3.2, 4.5, 0), body))
	end
	return kit("Container", children, { Kind = "Barrier" })
end

function Kit.Fence(width: number): Node
	local children = {
		part("Mesh", v(width, 8, 0.2), at(0, 4, 0), "steel", { transparency = 0.72, shadow = false }),
		detail("RailTop", v(width, 0.25, 0.25), at(0, 8, 0), "metalDark"),
		detail("RailLow", v(width, 0.25, 0.25), at(0, 0.5, 0), "metalDark"),
	}
	-- A mesh hides nobody and stops no bullet.
	children[1].properties.CanQuery = false
	for index = 0, math.floor(width / 8) do
		table.insert(
			children,
			detail(
				"Post",
				v(0.35, 8.4, 0.35),
				at(-width / 2 + math.min(index * 8, width), 4.2, 0),
				"metalDark"
			)
		)
	end
	return kit("Fence", children, { Kind = "Barrier" })
end

function Kit.Barrier(length: number): Node
	return kit("WaterBarrier", {
		part("Body", v(length, 3, 1.6), at(0, 1.5, 0), PAINT.cream),
		detail("Band", v(length + 0.04, 0.9, 1.64), at(0, 1.9, 0), "paintOchre"),
		detail("Foot", v(length, 0.5, 2), at(0, 0.25, 0), "black"),
	}, { Kind = "Barrier" })
end

function Kit.Cone(): Node
	return kit("Cone", {
		detail("Foot", v(1.4, 0.2, 1.4), at(0, 0.1, 0), "black"),
		pole("Low", 0.9, 1, at(0, 0.7, 0), "paintOchre", { detail = true }),
		pole("High", 0.5, 1, at(0, 1.7, 0), "white", { detail = true }),
	}, { Kind = "Barrier" })
end

-- A notice on two posts, readable from the side it faces.
function Kit.Banner(message: string, width: number): Node
	return kit("Banner", {
		pole("PostA", 0.35, 9, at(-width / 2, 4.5, 0.15), "metalDark", { detail = true }),
		pole("PostB", 0.35, 9, at(width / 2, 4.5, 0.15), "metalDark", { detail = true }),
		Build.sign("Board", message, v(width, 1.8, 0.15), at(0, 7.6, 0), "olive", "DADDD8"),
		Build.sign("BoardBack", message, v(width, 1.8, 0.15), at(0, 7.6, 0.3, 180), "olive", "DADDD8"),
	}, { Kind = "Street" })
end

-- Story props ----------------------------------------------------------------------------

function Kit.Crates(): Node
	return kit("Crates", {
		part("Large", v(3.4, 3, 3.2), at(-0.9, 1.5, 0), "cardboard"),
		detail("TapeA", v(3.44, 0.3, 0.5), at(-0.9, 2.9, 0), "cream"),
		detail("Small", v(2.4, 2, 2.2), at(1.9, 1, 0.5, 14), "cardboard"),
		detail("Top", v(2, 1.6, 2), at(-0.7, 3.8, 0.2, -11), "cardboard"),
	}, { Kind = "Prop" })
end

function Kit.Luggage(): Node
	return kit("Luggage", {
		detail("CaseA", v(1.8, 2.6, 0.9), at(0, 1.3, 0, 20), PAINT.maroon),
		detail("CaseB", v(2.6, 0.8, 1.7), at(2.1, 0.4, 0.6, -35), "fabricBlue"),
		detail("Handle", v(0.8, 0.9, 0.12), at(0, 3, 0, 20), "metalDark"),
		detail("Papers", v(2.4, 0.04, 1.8), at(-1.6, 0.05, 1.2, 40), "paint"),
	}, { Kind = "Prop" })
end

function Kit.MedicalTent(): Node
	local canvas: Style = { color = "9A9C8C", material = "Fabric" }
	return kit("MedicalTent", {
		-- Open on both long ends, so it is cover rather than a dead end.
		part("SideL", v(0.3, 7, 14), at(-6, 3.5, 0), canvas),
		part("SideR", v(0.3, 7, 14), at(6, 3.5, 0), canvas),
		detail("RoofL", v(14, 3, 6.2), at(-3, 8.5, 0, 90), canvas, "Wedge"),
		detail("RoofR", v(14, 3, 6.2), at(3, 8.5, 0, -90), canvas, "Wedge"),
		part("Cot", v(3, 1.6, 6.6), at(-3.9, 0.8, 1), "fabricBlue"),
		detail("Sheet", v(2.8, 0.2, 4), at(-3.9, 1.7, 2), "white"),
		part("Case", v(2.6, 2.2, 2.6), at(4.2, 1.1, 3.6), "olive"),
		detail("Lamp", v(0.6, 0.2, 5), at(0, 8.4, 0), "lampCool", nil, {
			Build.light({ kind = "Point", range = 18, brightness = 1.3, color = "C2D9DB" }),
		}),
		Build.sign("Name", "TRIAGE", v(5, 1.4, 0.12), at(0, 7.4, -7.1), "olive", "DADDD8"),
	}, { Kind = "Prop" })
end

function Kit.Boards(width: number, height: number): Node
	local children = {}
	for index = 0, 2 do
		table.insert(
			children,
			detail("Plank", v(width, 0.9, 0.25), at(0, height * (0.2 + 0.3 * index), 0), "plank")
		)
	end
	return kit("Boards", children, { Kind = "Prop" })
end

-- Interior -------------------------------------------------------------------------------

function Kit.Desk(): Node
	return kit("Desk", {
		part("Top", v(6, 0.35, 3), at(0, 2.8, 0), "wood"),
		part("Drawers", v(1.8, 2.6, 2.7), at(2, 1.3, 0), "metal"),
		detail("Panel", v(6, 2.4, 0.2), at(0, 1.4, -1.35), "wood"),
		detail("Screen", v(2.2, 1.4, 0.15), at(-0.6, 3.9, -0.5, 180), "black"),
		detail("Stand", v(0.4, 0.5, 0.4), at(-0.6, 3.1, -0.5), "black"),
		detail("Papers", v(1.4, 0.12, 1.1), at(1.7, 3.05, 0.2, 12), "paint"),
	}, { Kind = "Interior" })
end

function Kit.Chair(): Node
	return kit("Chair", {
		detail("Seat", v(1.8, 0.3, 1.8), at(0, 1.6, 0), "fabricBlue"),
		detail("Back", v(1.8, 2, 0.3), at(0, 2.7, 0.8), "fabricBlue"),
		detail("Stem", v(0.4, 1.5, 0.4), at(0, 0.8, 0), "metalDark"),
		detail("Foot", v(1.6, 0.15, 1.6), at(0, 0.1, 0), "metalDark"),
	}, { Kind = "Interior" })
end

function Kit.Cabinets(count: number): Node
	local width = count * 1.9
	local children = { part("Row", v(width, 4.6, 1.8), at(0, 2.3, 0), "metal") }
	for index = 1, count - 1 do
		table.insert(
			children,
			detail("Seam", v(0.08, 4.4, 0.05), at(-width / 2 + index * 1.9, 2.3, -0.92), "metalDark")
		)
	end
	for index = 1, 2 do
		table.insert(children, detail("Rail", v(width, 0.08, 0.06), at(0, index * 1.5, -0.92), "metalDark"))
	end
	return kit("Cabinets", children, { Kind = "Interior" })
end

function Kit.Lockers(count: number): Node
	local width = count * 1.6
	local children = { part("Row", v(width, 7, 1.7), at(0, 3.5, 0), "policeNavy") }
	for index = 1, count - 1 do
		table.insert(
			children,
			detail("Seam", v(0.08, 6.8, 0.05), at(-width / 2 + index * 1.6, 3.5, -0.88), "black")
		)
	end
	table.insert(children, detail("Vents", v(width - 0.4, 0.5, 0.05), at(0, 6, -0.88), "metalDark"))
	return kit("Lockers", children, { Kind = "Interior" })
end

local GOODS = { "8C744B", "5E6F5A", "6B4A45", "586A78", "A39C86", "6F6A80" }

-- Two-sided shop shelf along Z. Rows of goods are single blocks, not separate items.
function Kit.Shelf(length: number, seed: number): Node
	local children = {
		part("Core", v(0.5, 5.4, length), at(0, 2.7, 0), "cream"),
		part("Base", v(2.6, 0.7, length), at(0, 0.35, 0), "metal"),
		detail("EndA", v(2.6, 5.4, 0.15), at(0, 2.7, -length / 2), "metal"),
		detail("EndB", v(2.6, 5.4, 0.15), at(0, 2.7, length / 2), "metal"),
	}
	for level = 1, 3 do
		local y = 0.7 + (level - 1) * 1.55
		if level > 1 then
			table.insert(children, detail("Board", v(2.5, 0.12, length), at(0, y, 0), "metal"))
		end
		for block = 0, 2 do
			local index = seed + level * 2 + block * 3
			-- Looted gaps.
			if index % 5 ~= 0 then
				local depth = length / 3 * (0.7 + (index % 3) * 0.1)
				table.insert(
					children,
					detail(
						"Goods",
						v(2.2, 0.75 + (index % 3) * 0.15, depth),
						at(0, y + 0.45, -length / 3 + block * length / 3),
						{ color = GOODS[index % #GOODS + 1], material = "SmoothPlastic" }
					)
				)
			end
		end
	end
	return kit("Shelf", children, { Kind = "Interior" })
end

function Kit.Fridge(doors: number, light: boolean?): Node
	local width = doors * 3
	local glow =
		detail("Back", v(width - 0.4, 6, 0.1), at(0, 4, 0.5), { color = "8FA5A8", material = "Neon" })
	if light then
		table.insert(
			glow.children,
			Build.light({
				kind = "Surface",
				range = 16,
				brightness = 1.5,
				color = "C2D9DB",
				angle = 130,
				face = "Front",
			})
		)
	end
	local children = {
		part("Case", v(width, 8, 1.4), at(0, 4, 1.3), PAINT.graphite),
		detail("Top", v(width, 0.8, 2.6), at(0, 7.6, 0), PAINT.graphite),
		part("Base", v(width, 0.9, 2.6), at(0, 0.45, 0), PAINT.graphite),
		glow,
		part("Glass", v(width, 6.3, 0.12), at(0, 4.05, -1.2), "glass", { glass = true, transparency = 0.8 }),
	}
	for index = 0, doors do
		table.insert(
			children,
			detail("Post", v(0.25, 6.4, 0.3), at(-width / 2 + index * 3, 4.05, -1.2), "metalDark")
		)
	end
	for level = 1, 3 do
		table.insert(
			children,
			detail("Drinks", v(width - 0.6, 0.9, 0.9), at(0, 0.6 + level * 1.7, -0.2), {
				color = GOODS[(level * 2 + doors) % #GOODS + 1],
				material = "SmoothPlastic",
			})
		)
	end
	return kit("Fridge", children, { Kind = "Interior" })
end

function Kit.Checkout(): Node
	return kit("Checkout", {
		part("Counter", v(9, 3.2, 2.6), at(0, 1.6, 0), "wood"),
		detail("Top", v(9.3, 0.25, 2.9), at(0, 3.3, 0), "steel"),
		detail("Register", v(1.6, 1.2, 1.4), at(2.2, 4, 0), "black"),
		detail("Screen", v(1.3, 0.9, 0.15), at(2.2, 5, -0.4, 180), "windowDim"),
		detail("Rack", v(2.6, 1.6, 0.8), at(-2.6, 4.2, -0.7), "fabricOchre"),
		detail("Panel", v(9.02, 1.2, 0.1), at(0, 1.8, -1.33), "paintOchre"),
	}, { Kind = "Interior" })
end

-- A recessed panel. Most rooms have a dead one; only some carry a light.
function Kit.CeilingLight(on: boolean, warm: boolean?, range: number?): Node
	local panel = detail(
		"Panel",
		v(6, 0.2, 1.4),
		at(0, 0, 0),
		if on then (if warm then "lampWarm" else "lampCool") else "lampOff"
	)
	if on then
		table.insert(
			panel.children,
			Build.light({
				kind = "Surface",
				range = range or 22,
				brightness = 1.6,
				color = if warm then "E8C68E" else "CFE1E1",
				angle = 150,
				face = "Bottom",
			})
		)
	end
	return kit("CeilingLight", {
		detail("Frame", v(6.4, 0.25, 1.8), at(0, 0.12, 0), "metal"),
		panel,
	}, { Kind = "Light" })
end

-- Rooftop --------------------------------------------------------------------------------

function Kit.AirUnit(): Node
	return kit("AirUnit", {
		part("Case", v(6, 4, 4.4), at(0, 2.4, 0), "steel"),
		detail("Feet", v(5.4, 0.5, 4), at(0, 0.25, 0), "metalDark"),
		pole("FanA", 2.4, 0.3, at(-1.4, 4.5, 0), "metalDark", { detail = true }),
		pole("FanB", 2.4, 0.3, at(1.4, 4.5, 0), "metalDark", { detail = true }),
		detail("Louvre", v(5, 2.4, 0.1), at(0, 2.5, -2.22), "metalDark"),
	}, { Kind = "Rooftop" })
end

function Kit.Vent(): Node
	return kit("Vent", {
		pole("Pipe", 1.4, 3, at(0, 1.5, 0), "steel"),
		pole("Cowl", 2.2, 0.6, at(0, 3.3, 0), "metalDark", { detail = true }),
	}, { Kind = "Rooftop" })
end

function Kit.WorkLight(): Node
	return kit("WorkLight", {
		detail("Stand", v(0.3, 6.4, 0.3), at(0, 3.2, 0), "metalDark"),
		detail("Foot", v(2.4, 0.2, 2.4), at(0, 0.1, 0), "metalDark"),
		detail("Bar", v(2.6, 0.2, 0.2), at(0, 6.4, 0), "metalDark"),
		detail("Lamp", v(2.4, 0.9, 0.4), at(0, 6.9, 0), "lampWarm", nil, {
			Build.light({ kind = "Point", range = 30, brightness = 1.6, color = "E8D2A6" }),
		}),
	}, { Kind = "Light" })
end

function Kit.WaterTank(): Node
	return kit("WaterTank", {
		pole("Tank", 9, 9, at(0, 10, 0), "plank", { detail = true, shadow = true }),
		pole("Lid", 9.6, 0.8, at(0, 14.9, 0), "metalDark", { detail = true }),
		detail("LegA", v(0.6, 6, 6.6), at(-2.8, 3, 0), "metalDark"),
		detail("LegB", v(0.6, 6, 6.6), at(2.8, 3, 0), "metalDark"),
	}, { Kind = "Rooftop" })
end

function Kit.Antenna(): Node
	return kit("Antenna", {
		pole("Mast", 0.35, 16, at(0, 8, 0), "steel", { detail = true }),
		detail("BarA", v(4, 0.2, 0.2), at(0, 13, 0), "steel"),
		detail("BarB", v(3, 0.2, 0.2), at(0, 11, 0), "steel"),
		detail("Lamp", v(0.5, 0.5, 0.5), at(0, 16.2, 0), { color = "8A4A42", material = "Neon" }, "Ball"),
	}, { Kind = "Rooftop" })
end

-- Every reusable model once, for the kit file.
function Kit.catalogue(): { Node }
	return {
		Kit.Sedan("silver"),
		Kit.PatrolCar(),
		Kit.Van("white", "MEDIC", "8C5A3C", true),
		Kit.Bus(),
		Kit.BoxTruck(),
		Kit.Streetlight(true),
		Kit.TrafficLight(),
		Kit.UtilityPole(),
		Kit.Cabinet(),
		Kit.TrashCan(),
		Kit.Dumpster(),
		Kit.Bench(),
		Kit.Hydrant(),
		Kit.VendingMachine(),
		Kit.BusStop(),
		Kit.StreetName("MERCER ST", "HOLLIS AVE"),
		Kit.Planter(),
		Kit.Kiosk(),
		Kit.JerseyBarrier(),
		Kit.PoliceBarrier(),
		Kit.Sandbags(),
		Kit.Container(),
		Kit.Fence(16),
		Kit.Barrier(8),
		Kit.Cone(),
		Kit.Banner("KEEP WITHIN THE LINE", 9),
		Kit.Crates(),
		Kit.Luggage(),
		Kit.MedicalTent(),
		Kit.Boards(6, 6),
		Kit.Desk(),
		Kit.Chair(),
		Kit.Cabinets(4),
		Kit.Lockers(5),
		Kit.Shelf(12, 1),
		Kit.Fridge(4, true),
		Kit.Checkout(),
		Kit.CeilingLight(true),
		Kit.AirUnit(),
		Kit.Vent(),
		Kit.WaterTank(),
		Kit.Antenna(),
		Kit.WorkLight(),
	}
end

return Kit
