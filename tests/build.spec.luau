-- Structural checks on the built place files. This is not engine or gameplay proof.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Config = require("../src/shared/Config")

local path = process.args[1] or "build/LastHost.rbxlx"
local testPath = process.args[2] or "build/LastHost-Test.rbxlx"
local urbanTestPath = process.args[3] or "build/LastHost-UrbanTest.rbxlx"
local game = roblox.deserializePlace(fs.readFile(path))

local passed = 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	passed += 1
end

local function find(root: any, ...: string): any
	local node = root
	for _, name in { ... } do
		node = node:FindFirstChild(name)
		assert(node, "FAILED: missing " .. table.concat({ ... }, "."))
	end
	return node
end

-- Settings that possession depends on
expect(game:GetService("Players").CharacterAutoLoads == false, "automatic respawn is off")
expect(
	game:GetService("Workspace").PlayerCharacterDestroyBehavior.Name == "Disabled",
	"replaced characters are not destroyed"
)
local remotes = find(game:GetService("ReplicatedStorage"), "LastHostRemotes"):GetChildren()
expect(#remotes == 6, "only the possession, combat and restart remotes exist")

local health = find(game:GetService("StarterPlayer"), "StarterCharacterScripts", "Health")
expect(health.ClassName == "Script", "default health regeneration is replaced")

-- Test tools exist only in the test place
local function countDevTest(place: any): number
	local count = 0
	for _, item in place:GetDescendants() do
		if item.Name:find("DevTest") then
			count += 1
		end
	end
	return count
end
expect(countDevTest(game) == 0, "main build has no test tools")
local testPlace = roblox.deserializePlace(fs.readFile(testPath))
expect(countDevTest(testPlace) == 3, "test build has the server and client test tools")
expect(
	#find(testPlace:GetService("ReplicatedStorage"), "LastHostRemotes"):GetChildren() == 6,
	"test build adds no remotes"
)
local urbanTestPlace = roblox.deserializePlace(fs.readFile(urbanTestPath))
expect(countDevTest(urbanTestPlace) == 3, "urban test build has the test tools")

-- Each place holds one environment
local function has(place: any, name: string): boolean
	return place:GetService("Workspace"):FindFirstChild(name) ~= nil
end
expect(has(game, Config.urban.name) and not has(game, Config.fixture.name), "main build is the city")
expect(
	has(testPlace, Config.fixture.name) and not has(testPlace, Config.urban.name),
	"test build is the arena"
)
expect(has(urbanTestPlace, Config.urban.name) and not has(urbanTestPlace, Config.fixture.name), "city bench")

-- The city, as generated
local city = find(game:GetService("Workspace"), Config.urban.name)
local authored = serde.decode("json", fs.readFile("src/world/UrbanMap.model.json"))
local function countNodes(node: any): number
	local total = 1
	for _, item in node.children or {} do
		total += countNodes(item)
	end
	return total
end
local cityParts = 0
for _, item in city:GetDescendants() do
	if item:IsA("BasePart") then
		cityParts += 1
		assert(item.Anchored and not item.CanTouch, `FAILED: {item:GetFullName()} is static`)
	end
	assert(not item:IsA("LuaSourceContainer"), `FAILED: {item:GetFullName()} is code`)
end
expect(#city:GetDescendants() + 1 == countNodes(authored), "every instance of the map is in the place")
expect(cityParts > 1000, "with its parts")
for name, value in authored.attributes do
	expect(city:GetAttribute(name) == value, `map attribute {name}`)
end
for _, name in { "Survivors", "Infected", "Zones", "Entrances", "Floors", "NavPoints", "Routes" } do
	expect(#find(city, Config.urban.descriptorName, name):GetChildren() > 0, `descriptor {name}`)
end
for _, item in find(city, Config.urban.descriptorName):GetDescendants() do
	if item:IsA("BasePart") then
		assert(
			not item.CanCollide and not item.CanQuery and item.Transparency == 1,
			`FAILED: {item.Name} is only a marker`
		)
	end
end
local cityLight, arenaLight = game:GetService("Lighting"), testPlace:GetService("Lighting")
expect(cityLight.LightingStyle.Name == "Realistic", "lighting style")
expect(cityLight.ClockTime > 18 and arenaLight.ClockTime == 14, "night in the city, day in the arena")
expect(find(cityLight, "Atmosphere").Density <= 0.35, "restrained atmosphere")

-- Source mapping
local shared = find(game:GetService("ReplicatedStorage"), "LastHostShared")
for _, name in
	{ "Appearance", "CombatProtocol", "Config", "ConfigValidator", "PossessionProtocol", "WeaponModels" }
do
	local module = find(shared, name)
	expect(module.ClassName == "ModuleScript", name .. " is a ModuleScript")
	expect(module.Source == fs.readFile(`src/shared/{name}.luau`), name .. " matches source")
end
local server = find(game:GetService("ServerScriptService"), "LastHostServer", "Bootstrap")
expect(server.ClassName == "Script", "server bootstrap is a Script")
local serverRoot = find(game:GetService("ServerScriptService"), "LastHostServer")
for _, path in
	{
		"Environment",
		"Encounter",
		"GameSession",
		"Core/Population",
		"Core/Mission",
		"Core/Migration",
		"Core/Streets",
		"Core/MovementGuard",
		"Core/AI/Tiers",
		"Engine/HostFactory",
	}
do
	local module = find(serverRoot, table.unpack(path:split("/")))
	expect(module.Source == fs.readFile(`src/server/{path}.luau`), path .. " matches source")
end
local client = find(game:GetService("StarterPlayer"), "StarterPlayerScripts", "LastHostClient", "Bootstrap")
expect(client.ClassName == "LocalScript", "client bootstrap is a LocalScript")
local clientRoot = find(game:GetService("StarterPlayer"), "StarterPlayerScripts", "LastHostClient")
for _, path in
	{
		"ControllerHandle",
		"Core/PossessionClient",
		"Core/Targeting",
		"Core/CameraTransition",
		"Core/HudModel",
		"Core/Layout",
		"Core/Locomotion",
		"Core/CombatClient",
		"Core/Recoil",
		"Core/NpcPresentation",
		"View/NpcView",
		"Core/AssetBudget",
		"Core/VisualQuality",
		"View/SceneDetail",
		"View/CombatEffects",
		"View/CameraController",
		"View/Highlights",
		"View/Hud",
		"View/Input",
		"View/Movement",
	}
do
	local module = find(clientRoot, table.unpack(path:split("/")))
	expect(module.Source == fs.readFile(`src/client/{path}.luau`), path .. " matches source")
end

-- Technical arena
local workspace = testPlace:GetService("Workspace")
local fixture = find(workspace, Config.fixture.name)
local spawn = find(fixture, Config.fixture.spawnName)
local markers = find(fixture, Config.fixture.markerFolderName)
expect(spawn.ClassName == "SpawnLocation" and spawn.Neutral, "neutral spawn")

local solids = {}
for _, item in fixture:GetDescendants() do
	if item:IsA("BasePart") then
		expect(item.Anchored, item.Name .. " anchored")
		if item.CanCollide then
			table.insert(solids, item)
		end
	end
end
expect(find(fixture, "Floor").Size == roblox.Vector3.new(112, 1, 112), "floor size serialized")
expect(find(fixture, "Floor").CFrame.Position.Y == -0.5, "floor position serialized")

for _, name in Config.fixture.markerNames do
	local marker = find(markers, name)
	expect(not marker.CanCollide and not marker.CanQuery and not marker.CanTouch, name .. " is inert")
end

-- Axis-aligned geometry checks (every fixture part is unrotated)
local function overlaps(aPos: any, aSize: any, bPos: any, bSize: any): boolean
	return math.abs(aPos.X - bPos.X) < (aSize.X + bSize.X) / 2
		and math.abs(aPos.Y - bPos.Y) < (aSize.Y + bSize.Y) / 2
		and math.abs(aPos.Z - bPos.Z) < (aSize.Z + bSize.Z) / 2
end

local function blocked(from: any, to: any): boolean
	local delta = to - from
	for _, part in solids do
		local low, high = part.CFrame.Position - part.Size / 2, part.CFrame.Position + part.Size / 2
		local enter, exit, hit = 0, 1, true
		for _, axis in { "X", "Y", "Z" } do
			local origin, step = from[axis], delta[axis]
			if step == 0 then
				hit = hit and origin >= low[axis] and origin <= high[axis]
			else
				local a, b = (low[axis] - origin) / step, (high[axis] - origin) / step
				enter, exit = math.max(enter, math.min(a, b)), math.min(exit, math.max(a, b))
			end
		end
		if hit and enter <= exit then
			return true
		end
	end
	return false
end

-- Character-sized clearance above the spawn pad and at each marker
local body = roblox.Vector3.new(4, 5, 4)
local spawnEye = roblox.Vector3.new(spawn.CFrame.Position.X, 3.6, spawn.CFrame.Position.Z)
local positions = { spawnEye }
for _, name in Config.fixture.markerNames do
	table.insert(positions, find(markers, name).CFrame.Position)
end
for index, position in positions do
	for _, part in solids do
		expect(
			not overlaps(position + roblox.Vector3.new(0, 0.5, 0), body, part.CFrame.Position, part.Size),
			`position {index} clear of {part.Name}`
		)
	end
end

local function at(name: string): any
	return find(markers, name).CFrame.Position
end
local origin = roblox.Vector3.new(spawn.CFrame.Position.X, 3, spawn.CFrame.Position.Z)
expect(not blocked(origin, at("Human_Open_A")), "near target visible from spawn")
expect(not blocked(origin, at("Human_Open_B")), "far target visible from spawn")
for _, name in { "Human_Unavailable", "Human_Controlled" } do
	expect(
		not blocked(origin, at(name)) and (at(name) - origin).Magnitude < 100,
		name .. " is otherwise eligible"
	)
end
expect(blocked(origin, at("Human_Occluded")), "occluded target hidden from spawn")
expect((at("Human_Occluded") - origin).Magnitude < 100, "occluded target within 100 studs")
expect((at("Human_Open_A") - origin).Magnitude < 100, "near target within 100 studs")
expect((at("Human_Open_B") - origin).Magnitude > 100, "far target beyond 100 studs")

-- The live encounter starts clear of geometry and away from the player spawn
local spawnAt = roblox.Vector3.new(spawn.CFrame.Position.X, 3, spawn.CFrame.Position.Z)
local starts: { any } = {}
for _, entry in Config.encounter.humans do
	table.insert(starts, { position = entry.position, walker = false })
end
for _, position in Config.encounter.walkers do
	table.insert(starts, { position = position, walker = true })
end
for index, start in starts do
	local position = roblox.Vector3.new(table.unpack(start.position))
	for _, part in solids do
		expect(
			not overlaps(position + roblox.Vector3.new(0, 0.5, 0), body, part.CFrame.Position, part.Size),
			`encounter start {index} clear of {part.Name}`
		)
	end
	if start.walker then
		expect((position - spawnAt).Magnitude >= 40, `walker {index} starts away from the player`)
	end
end

print(`build.spec: {passed} checks passed ({path})`)
