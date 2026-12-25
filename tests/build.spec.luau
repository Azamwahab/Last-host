-- Structural checks on the built place file. This is not engine or gameplay proof.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Config = require("../src/shared/Config")

local path = process.args[1] or "build/LastHost.rbxlx"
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

-- Source mapping
local shared = find(game:GetService("ReplicatedStorage"), "LastHostShared")
for _, name in { "Config", "ConfigValidator" } do
	local module = find(shared, name)
	expect(module.ClassName == "ModuleScript", name .. " is a ModuleScript")
	expect(module.Source == fs.readFile(`src/shared/{name}.luau`), name .. " matches source")
end
local server = find(game:GetService("ServerScriptService"), "LastHostServer", "Bootstrap")
expect(server.ClassName == "Script", "server bootstrap is a Script")
local client = find(game:GetService("StarterPlayer"), "StarterPlayerScripts", "LastHostClient", "Bootstrap")
expect(client.ClassName == "LocalScript", "client bootstrap is a LocalScript")

-- Fixture
local workspace = game:GetService("Workspace")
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
		expect(not overlaps(position + roblox.Vector3.new(0, 0.5, 0), body, part.CFrame.Position, part.Size), `position {index} clear of {part.Name}`)
	end
end

local function at(name: string): any
	return find(markers, name).CFrame.Position
end
local origin = roblox.Vector3.new(spawn.CFrame.Position.X, 3, spawn.CFrame.Position.Z)
expect(not blocked(origin, at("Human_Open_A")), "near target visible from spawn")
expect(not blocked(origin, at("Human_Open_B")), "far target visible from spawn")
expect(blocked(origin, at("Human_Occluded")), "occluded target hidden from spawn")
expect((at("Human_Open_A") - origin).Magnitude < 100, "near target within 100 studs")
expect((at("Human_Open_B") - origin).Magnitude > 100, "far target beyond 100 studs")

print(`build.spec: {passed} checks passed ({path})`)
