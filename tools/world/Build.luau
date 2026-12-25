--!strict
--[[
	Building blocks for authored map geometry. Runs under Lune only; nothing here ships.

	Conventions: 1 unit = 1 stud, Y is up, models are built around their bottom centre and
	face -Z. A solid blocks bodies, shots and sight. A detail is only seen. Glass blocks
	bodies and melee but not shots or possession sight.
]]

local roblox = require("@lune/roblox")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

export type Node = {
	className: string,
	name: string,
	size: any?,
	at: any?,
	properties: { [string]: any },
	attributes: { [string]: any },
	children: { Node },
}
export type Style = { color: string, material: string }
export type Options = {
	detail: boolean?,
	glass: boolean?,
	shape: string?,
	transparency: number?,
	shadow: boolean?,
	attributes: { [string]: any }?,
}

local Build = {}

-- Art-direction palette with the material each surface uses.
Build.styles = {
	asphalt = { color = "2B3036", material = "Asphalt" },
	asphaltWorn = { color = "343A3F", material = "Asphalt" },
	alley = { color = "3A3F42", material = "Concrete" },
	sidewalk = { color = "70777A", material = "Pavement" },
	forecourt = { color = "666D6F", material = "Pavement" },
	curb = { color = "8E938F", material = "Concrete" },
	concrete = { color = "737B7C", material = "Concrete" },
	concreteDark = { color = "50575A", material = "Concrete" },
	paint = { color = "B9BAB0", material = "SmoothPlastic" },
	paintOchre = { color = "A3854F", material = "SmoothPlastic" },
	plaster = { color = "A89D8B", material = "Plaster" },
	plasterCool = { color = "8F9896", material = "Plaster" },
	cream = { color = "B3AB9A", material = "Plaster" },
	policeWall = { color = "77858F", material = "Plaster" },
	policeNavy = { color = "34475B", material = "SmoothPlastic" },
	brick = { color = "66554E", material = "Brick" },
	brickDark = { color = "52453F", material = "Brick" },
	brickOchre = { color = "75654F", material = "Brick" },
	metal = { color = "555F65", material = "Metal" },
	metalDark = { color = "33393D", material = "Metal" },
	steel = { color = "8A9296", material = "Metal" },
	shutter = { color = "667078", material = "Metal" },
	rust = { color = "6A564A", material = "CorrodedMetal" },
	tread = { color = "5B6469", material = "DiamondPlate" },
	utility = { color = "827C62", material = "Metal" },
	olive = { color = "5B6551", material = "Fabric" },
	sandbag = { color = "8A7F66", material = "Fabric" },
	decay = { color = "464E3E", material = "Grass" },
	roof = { color = "3D4347", material = "Concrete" },
	tile = { color = "8B8E88", material = "CeramicTiles" },
	tileWarm = { color = "9A917F", material = "CeramicTiles" },
	carpet = { color = "46505A", material = "Carpet" },
	wood = { color = "7A6450", material = "Wood" },
	plank = { color = "756452", material = "WoodPlanks" },
	cardboard = { color = "8E7658", material = "Cardboard" },
	rubber = { color = "1F2225", material = "Rubber" },
	black = { color = "1B1E21", material = "SmoothPlastic" },
	maroonBoard = { color = "5A3A36", material = "SmoothPlastic" },
	white = { color = "C5C8C1", material = "SmoothPlastic" },
	fabricBlue = { color = "3F4E5E", material = "Fabric" },
	fabricOchre = { color = "8C744B", material = "Fabric" },
	windowDark = { color = "1D2730", material = "SmoothPlastic" },
	windowDim = { color = "2C3942", material = "SmoothPlastic" },
	windowWarm = { color = "8F7143", material = "Neon" },
	windowCool = { color = "5E7476", material = "Neon" },
	lampWarm = { color = "F0CE92", material = "Neon" },
	lampCool = { color = "D3E6E6", material = "Neon" },
	lampOff = { color = "5A5E5E", material = "SmoothPlastic" },
	glass = { color = "8FA6AE", material = "Glass" },
} :: { [string]: Style }

function Build.at(x: number, y: number, z: number, yaw: number?): any
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

function Build.pitch(degrees: number): any
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

function Build.roll(degrees: number): any
	return CFrame.Angles(0, 0, math.rad(degrees))
end

local function toCFrame(value: any): any
	return if typeof(value) == "CFrame" then value else CFrame.new(value.X, value.Y, value.Z)
end

function Build.v(x: number, y: number, z: number): any
	return Vector3.new(x, y, z)
end

-- style may be a palette name or a table, for painted variants of one shape.
function Build.part(
	name: string,
	size: any,
	at: any,
	style: any,
	options: Options?,
	children: { Node }?
): Node
	local set: Options = options or {}
	local look: Style = if type(style) == "string"
		then assert(Build.styles[style], `no style {style}`)
		else style
	local wedge = set.shape == "Wedge"
	local properties: { [string]: any } = { Color = look.color, Material = look.material }
	if set.shape and not wedge then
		properties.Shape = set.shape
	end
	if set.detail then
		properties.CanCollide = false
		properties.CanQuery = false
		-- Small pieces never cast shadows; the solids behind them do.
		properties.CastShadow = set.shadow == true
	elseif set.shadow == false then
		properties.CastShadow = false
	end
	if set.glass then
		properties.CanQuery = false
		properties.CastShadow = false
		properties.Transparency = set.transparency or 0.62
	elseif set.transparency then
		properties.Transparency = set.transparency
	end
	return {
		className = if wedge then "WedgePart" else "Part",
		name = name,
		size = size,
		at = toCFrame(at),
		properties = properties,
		attributes = set.attributes or {},
		children = children or {},
	}
end

function Build.detail(name: string, size: any, at: any, style: any, shape: string?, children: { Node }?): Node
	return Build.part(name, size, at, style, { detail = true, shape = shape }, children)
end

-- An upright cylinder. Roblox cylinders lie along X.
function Build.pole(
	name: string,
	diameter: number,
	height: number,
	at: any,
	style: any,
	options: Options?
): Node
	local set: Options = table.clone(options or {} :: Options)
	set.shape = "Cylinder"
	return Build.part(
		name,
		Vector3.new(height, diameter, diameter),
		toCFrame(at) * CFrame.Angles(0, 0, math.rad(90)),
		style,
		set
	)
end

-- Blocks bodies without being seen or hit: only for containment behind a visible barrier
-- and for ramps under stairs.
function Build.unseen(name: string, size: any, at: any, query: boolean, shape: string?): Node
	local node = Build.part(name, size, at, "concrete", { shape = shape, transparency = 1 })
	node.properties.CastShadow = false
	if not query then
		node.properties.CanQuery = false
	end
	return node
end

function Build.object(
	className: string,
	name: string,
	properties: { [string]: any }?,
	children: { Node }?
): Node
	return {
		className = className,
		name = name,
		properties = properties or {},
		attributes = {},
		children = children or {},
	}
end

function Build.model(name: string, children: { Node }, attributes: { [string]: any }?): Node
	local node = Build.object("Model", name, nil, children)
	node.attributes = attributes or {}
	return node
end

function Build.folder(name: string, children: { Node }): Node
	return Build.object("Folder", name, nil, children)
end

local function copy(node: Node, move: any): Node
	local children = {}
	for _, child in node.children do
		table.insert(children, copy(child, move))
	end
	return {
		className = node.className,
		name = node.name,
		size = node.size,
		at = if node.at then move * node.at else nil,
		properties = node.properties,
		attributes = node.attributes,
		children = children,
	}
end

-- A copy of a model built around the origin, standing at the given frame.
function Build.place(node: Node, x: number, y: number, z: number, yaw: number?): Node
	return copy(node, Build.at(x, y, z, yaw))
end

function Build.placeAt(node: Node, frame: any): Node
	return copy(node, frame)
end

export type Light = {
	kind: "Spot" | "Point" | "Surface",
	range: number,
	brightness: number,
	color: string,
	angle: number?,
	face: string?,
	shadows: boolean?,
}

function Build.light(light: Light): Node
	local properties: { [string]: any } =
		{ Range = light.range, Brightness = light.brightness, Color = light.color }
	if light.kind ~= "Point" then
		properties.Angle = light.angle or 100
		properties.Face = light.face or "Bottom"
	end
	if light.shadows then
		properties.Shadows = true
	end
	return Build.object(`{light.kind}Light`, "Light", properties)
end

-- Text on a board. Every name on the map is invented for this project.
function Build.sign(
	name: string,
	text: string,
	size: any,
	at: any,
	board: any,
	ink: string,
	lit: boolean?,
	light: Node?
): Node
	local label = Build.object("TextLabel", "Label", {
		Text = text,
		TextColor3 = ink,
		TextScaled = true,
		BackgroundTransparency = 1,
		Font = "GothamBold",
		Size = { UDim2 = { { 0.92, 0 }, { 0.78, 0 } } },
		Position = { UDim2 = { { 0.04, 0 }, { 0.11, 0 } } },
	})
	local gui = Build.object("SurfaceGui", "Text", {
		Face = "Front",
		SizingMode = "PixelsPerStud",
		PixelsPerStud = 24,
		LightInfluence = if lit then 0 else 1,
		MaxDistance = 160,
	}, { label })
	return Build.detail(name, size, at, board, nil, if light then { gui, light } else { gui })
end

-- Serialization --------------------------------------------------------------------------

local function rounded(value: number): number
	local result = math.round(value * 1000) / 1000
	return if result == 0 then 0 else result
end

local function text(value: any): string
	local kind = type(value)
	if kind == "string" then
		return '"' .. value:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
	elseif kind == "number" then
		return tostring(rounded(value))
	elseif kind == "boolean" then
		return tostring(value)
	end
	local parts = {}
	if #value > 0 then
		for _, item in value do
			table.insert(parts, text(item))
		end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local keys = {}
	for key in value do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		table.insert(parts, `"{key}":{text(value[key])}`)
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function color(hex: string): { number }
	local channels = {}
	for index = 1, 5, 2 do
		table.insert(channels, (tonumber(hex:sub(index, index + 1), 16) :: number) / 255)
	end
	return channels
end

-- One instance per line, so a change to the map reads as a change to the map.
local function write(node: Node, depth: number, lines: { string }, suffix: string)
	local properties: { [string]: any } = table.clone(node.properties)
	for _, key in { "Color", "TextColor3" } do
		if type(properties[key]) == "string" then
			properties[key] = color(properties[key])
		end
	end
	if node.size then
		properties.Anchored = true
		properties.CanTouch = false
		properties.Size = { node.size.X, node.size.Y, node.size.Z }
		properties.CFrame = { node.at:GetComponents() }
	end
	local fields = { `"className":"{node.className}"` }
	if depth > 0 then -- Rojo names the root after its file
		table.insert(fields, `"name":{text(node.name)}`)
	end
	if next(properties) then
		table.insert(fields, `"properties":{text(properties)}`)
	end
	if next(node.attributes) then
		table.insert(fields, `"attributes":{text(node.attributes)}`)
	end
	local indent = string.rep(" ", depth)
	if #node.children == 0 then
		table.insert(lines, `{indent}\{{table.concat(fields, ",")}\}{suffix}`)
		return
	end
	table.insert(lines, `{indent}\{{table.concat(fields, ",")},"children":[`)
	for index, child in node.children do
		write(child, depth + 1, lines, if index < #node.children then "," else "")
	end
	table.insert(lines, `{indent}]\}{suffix}`)
end

function Build.toJson(node: Node): string
	local lines: { string } = {}
	write(node, 0, lines, "")
	return table.concat(lines, "\n") .. "\n"
end

return Build
