--!strict
--[[
	Where a run takes place. Reads whichever map the place contains and returns one plain
	description of it, so no gameplay code depends on a particular map: the technical arena
	takes its values from Config, and an authored map carries them in its Descriptor folder.
	See MAP_DESIGN.md for the descriptor contract.

	The map itself is static. Nothing here, or in a restart, changes or rebuilds it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Streets = require("./Core/Streets")
local Types = require("./Core/AI/Types")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Appearance = require(shared:WaitForChild("Appearance"))
local Config = require(shared:WaitForChild("Config"))

export type Start = {
	classId: string,
	position: Vector3,
	facing: number, -- degrees
	baseline: boolean, -- one of the four survivors every encounter has
	group: string,
	appearanceId: string?,
}

export type Region = { name: string, attributes: { [string]: any }, position: Vector3, size: Vector3 }

export type Environment = {
	name: string,
	spawn: Vector3,
	spawnFacing: number,
	humans: { Start },
	infected: { Start },
	-- True if the infected are records that receive rigs as needed.
	usesPopulation: boolean,
	space: Types.Space,
	streets: Streets.Streets?, -- where infected without a rig may move
	zones: { Region },
	entrances: { Region },
	floors: { Region },
	ai: any, -- Config.ai with this map's values
	markers: Instance?, -- technical arena only: possession fixtures
}

local Environment = {}

local SPAWN_HEIGHT = 3.5

local function toPosition(value: { number }): Vector3
	return Vector3.new(value[1], value[2], value[3])
end

local function child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), `[LastHost] {parent.Name} has no {name}`)
end

local function part(parent: Instance, name: string): BasePart
	local item = child(parent, name)
	assert(item:IsA("BasePart"), `[LastHost] {name} is not a part`)
	return item
end

-- Markers in a fixed order, so the same place always starts the same way.
local function sorted(folder: Instance): { BasePart }
	local list: { BasePart } = {}
	for _, item in folder:GetChildren() do
		assert(item:IsA("BasePart"), `[LastHost] {folder.Name}.{item.Name} is not a marker part`)
		table.insert(list, item)
	end
	assert(#list > 0, `[LastHost] {folder.Name} is empty`)
	table.sort(list, function(a: BasePart, b: BasePart)
		return a.Name < b.Name
	end)
	return list
end

local function regions(folder: Instance): { Region }
	local list: { Region } = {}
	for _, marker in sorted(folder) do
		table.insert(list, {
			name = marker.Name,
			attributes = marker:GetAttributes(),
			position = marker.Position,
			size = marker.Size,
		})
	end
	return list
end

local function arena(fixture: Instance): Environment
	local pad = part(fixture, Config.fixture.spawnName)
	local markers = child(fixture, Config.fixture.markerFolderName)
	for _, name in Config.fixture.markerNames do
		child(markers, name)
	end
	local humans: { Start }, infected: { Start } = {}, {}
	for _, entry in Config.encounter.humans do
		table.insert(humans, {
			classId = entry.classId,
			position = toPosition(entry.position),
			facing = 0,
			baseline = true,
			group = "Arena",
		})
	end
	for _, position in Config.encounter.walkers do
		table.insert(infected, {
			classId = "Walker",
			position = toPosition(position),
			facing = 0,
			baseline = true,
			group = "Arena",
		})
	end
	return {
		name = Config.fixture.name,
		spawn = pad.Position + Vector3.new(0, SPAWN_HEIGHT, 0),
		spawnFacing = 0,
		humans = humans,
		infected = infected,
		usesPopulation = false,
		space = { bounds = Config.fixture.bounds, points = {} },
		streets = nil,
		zones = {},
		entrances = {},
		floors = {},
		ai = Config.ai,
		markers = markers,
	}
end

local function urban(map: Instance): Environment
	local descriptor = child(map, Config.urban.descriptorName)
	local spawn = part(descriptor, "PlayerSpawn")
	local humans: { Start }, infected: { Start } = {}, {}
	for _, marker in sorted(child(descriptor, "Survivors")) do
		local classId = marker:GetAttribute("ClassId") :: string
		local class = Config.hostClasses[classId]
		assert(class and class.faction == "Human", `[LastHost] {marker.Name} has no survivor class`)
		table.insert(humans, {
			classId = classId,
			position = marker.Position,
			facing = (#humans * 137) % 360,
			baseline = marker:GetAttribute("Baseline") == true,
			group = (marker:GetAttribute("Zone") or "Street") :: string,
		})
	end
	for index, marker in sorted(child(descriptor, "Infected")) do
		local away = (marker.Position - spawn.Position).Magnitude
		assert(
			away >= Config.urban.minSpawnDistance,
			`[LastHost] {marker.Name} is only {math.floor(away)} studs from the player spawn`
		)
		-- A step that shares no factor with the number of looks mixes neighbours.
		local look = assert(Appearance.pick("Walker", index * 5), "[LastHost] no infected looks")
		table.insert(infected, {
			classId = "Walker",
			position = marker.Position,
			facing = (index * 137) % 360,
			baseline = false,
			group = (marker:GetAttribute("Group") or "Street") :: string,
			appearanceId = look.id,
		})
	end
	local points: { any } = {}
	for _, marker in sorted(child(descriptor, "NavPoints")) do
		local at = marker.Position
		table.insert(points, { x = at.X, y = at.Y, z = at.Z })
	end
	local nodes: { Streets.Node } = {}
	for _, marker in sorted(child(descriptor, "Routes")) do
		local links = marker:GetAttribute("Links")
		local at = marker.Position
		local node: Streets.Node = {
			name = marker.Name,
			position = { x = at.X, y = at.Y, z = at.Z },
			links = {},
		}
		if type(links) == "string" and links ~= "" then
			node.links = links:split(" ")
		end
		table.insert(nodes, node)
	end
	local bounds: any = {}
	for _, name in { "minX", "maxX", "minZ", "maxZ" } do
		bounds[name] = assert(map:GetAttribute(name), `[LastHost] {map.Name} has no {name}`)
	end
	local ai: any = table.clone(Config.ai)
	for key, value in Config.urban.ai :: any do
		ai[key] = value
	end
	return {
		name = Config.urban.name,
		spawn = spawn.Position,
		spawnFacing = (spawn:GetAttribute("Facing") or 0) :: number,
		humans = humans,
		infected = infected,
		usesPopulation = true,
		space = { bounds = bounds, points = points },
		streets = Streets.new(nodes),
		zones = regions(child(descriptor, "Zones")),
		entrances = regions(child(descriptor, "Entrances")),
		floors = regions(child(descriptor, "Floors")),
		ai = ai,
		markers = nil,
	}
end

-- Fails loudly if the place has no usable map, before any session starts.
function Environment.load(): Environment
	local map = workspace:FindFirstChild(Config.urban.name)
	if map then
		return urban(map)
	end
	local fixture = workspace:FindFirstChild(Config.fixture.name)
	return arena(assert(fixture, "[LastHost] the place contains no known map"))
end

return Environment
