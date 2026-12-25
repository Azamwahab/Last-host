--!strict
-- Validates config and the fixture, then runs one session at a time for this server.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))
local ConfigValidator = require(shared:WaitForChild("ConfigValidator"))
local Encounter = require("./Encounter")
local GameSession = require("./GameSession")
local PossessionProtocol = require(shared:WaitForChild("PossessionProtocol"))
local RunLifecycle = require("./Core/RunLifecycle")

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

local LIFECYCLE_INTERVAL = 1

-- DevTest exists only in places built from test.project.json, and runs only in Studio.
local devTest: any = nil
local devModule = script.Parent and script.Parent:FindFirstChild("DevTest")
if devModule and devModule:IsA("ModuleScript") and Config.isTestFixture and RunService:IsStudio() then
	devTest = (require :: any)(devModule)
end

local lifecycle = RunLifecycle.new({
	settings = Config.run,
	open = function()
		local session = GameSession.new(HttpService:GenerateGUID(false), spawnPosition)
		session.ai:setEnabled(false) -- nobody hunts a player who is still loading
		return session :: any
	end,
	populate = function(session)
		return if devTest then devTest.populate(session, markers) else Encounter.start(session)
	end,
	ready = function(session)
		if not devTest then
			session.ai:setEnabled(true)
		end
	end,
	spawn = function(step)
		task.spawn(step)
	end,
	now = os.clock,
	log = function(message)
		warn(`[LastHost] {message}`)
	end,
})

-- Connected once for the server's lifetime; sessions come and go behind it.
local remotes = ReplicatedStorage:WaitForChild(PossessionProtocol.folderName)
local restartRemote = remotes:WaitForChild(PossessionProtocol.restartName) :: RemoteEvent
restartRemote.OnServerEvent:Connect(function(player: Player, payload: any)
	lifecycle:request(player, payload)
end)

if devTest then
	devTest.install(lifecycle, markers)
end
lifecycle:start()

local function onPlayerAdded(player: Player)
	lifecycle:addPlayer(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	lifecycle:removePlayer(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
task.spawn(function()
	while lifecycle:state() ~= "Closed" do
		task.wait(LIFECYCLE_INTERVAL)
		lifecycle:update()
	end
end)
game:BindToClose(function()
	lifecycle:close()
end)

print(`[LastHost] server ready: {Config.candidateId}`)
