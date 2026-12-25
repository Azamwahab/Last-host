--!strict
-- Validates config and the fixture, then runs one session for this server.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))
local ConfigValidator = require(shared:WaitForChild("ConfigValidator"))
local Encounter = require("./Encounter")
local GameSession = require("./GameSession")

local errors = ConfigValidator.validate(Config)
assert(#errors == 0, "[LastHost] invalid config: " .. table.concat(errors, "; "))
assert(
	not Players.CharacterAutoLoads,
	"[LastHost] CharacterAutoLoads must be off; bodies are never respawned"
)

local fixture = assert(workspace:FindFirstChild(Config.fixture.name), "[LastHost] test fixture is missing")
local spawnPad = fixture:FindFirstChild(Config.fixture.spawnName)
assert(spawnPad and spawnPad:IsA("BasePart"), "[LastHost] safe spawn is missing")
local markers =
	assert(fixture:FindFirstChild(Config.fixture.markerFolderName), "[LastHost] markers are missing")
for _, name in Config.fixture.markerNames do
	assert(markers:FindFirstChild(name), "[LastHost] marker is missing: " .. name)
end

local SPAWN_HEIGHT = 3.5
local spawnPosition = spawnPad.Position + Vector3.new(0, SPAWN_HEIGHT, 0)

local session = GameSession.new(HttpService:GenerateGUID(false))

-- DevTest exists only in places built from test.project.json, and runs only in Studio.
local devTest = script.Parent and script.Parent:FindFirstChild("DevTest")
if devTest and devTest:IsA("ModuleScript") and Config.isTestFixture and RunService:IsStudio() then
	task.spawn((require :: any)(devTest).start, session, markers)
else
	task.spawn(Encounter.start, session)
end

local function onPlayerAdded(player: Player)
	session:addPlayer(player, spawnPosition)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	session:removePlayer(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
game:BindToClose(function()
	session:close()
end)

print(`[LastHost] server ready: {Config.candidateId}`)
