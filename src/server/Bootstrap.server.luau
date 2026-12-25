--!strict
-- Validates config and the map, then runs one session at a time for this server.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))
local ConfigValidator = require(shared:WaitForChild("ConfigValidator"))
local Encounter = require("./Encounter")
local Environment = require("./Environment")
local GameSession = require("./GameSession")
local PossessionProtocol = require(shared:WaitForChild("PossessionProtocol"))
local RunLifecycle = require("./Core/RunLifecycle")

local errors = ConfigValidator.validate(Config)
assert(#errors == 0, "[LastHost] invalid config: " .. table.concat(errors, "; "))
assert(
	not Players.CharacterAutoLoads,
	"[LastHost] CharacterAutoLoads must be off; bodies are never respawned"
)

local environment = Environment.load()

local LIFECYCLE_INTERVAL = 1
local READY_INTERVAL = 0.1

-- DevTest exists only in places built from test.project.json, and runs only in Studio.
local devTest: any = nil
local devModule = script.Parent and script.Parent:FindFirstChild("DevTest")
if devModule and devModule:IsA("ModuleScript") and Config.isTestFixture and RunService:IsStudio() then
	devTest = (require :: any)(devModule)
end

-- Players whose client has sent anything: its scripts run and it can show the game.
local loaded: { [Player]: boolean } = {}
local lifecycle: RunLifecycle.RunLifecycle

-- The infected start once a player controls a body and can see it, or after a limit.
local function wake(session: any)
	task.spawn(function()
		local deadline: number? = nil
		while lifecycle.session == session and not session:isOver() do
			for _, player in Players:GetPlayers() do
				if session:phaseOf(player) == "Active" then
					local limit = deadline or os.clock() + Config.run.clientWait
					deadline = limit
					if loaded[player] or os.clock() >= limit then
						session.ai:setEnabled(true)
						return
					end
				end
			end
			task.wait(READY_INTERVAL)
		end
	end)
end

lifecycle = RunLifecycle.new({
	settings = Config.run,
	open = function()
		local session = GameSession.new(HttpService:GenerateGUID(false), environment)
		session.ai:setEnabled(false) -- nobody hunts a player who is still loading
		return session :: any
	end,
	populate = function(session)
		return if devTest
			then devTest.populate(session, environment)
			else Encounter.start(session, environment)
	end,
	ready = function(session)
		if not devTest then
			wake(session)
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
	loaded[player] = true
	lifecycle:request(player, payload)
end)

local queryRemote = remotes:WaitForChild(PossessionProtocol.queryName) :: RemoteEvent
queryRemote.OnServerEvent:Connect(function(player: Player)
	loaded[player] = true
end)

if devTest then
	devTest.install(lifecycle, environment)
end
lifecycle:start()

local function onPlayerAdded(player: Player)
	lifecycle:addPlayer(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	loaded[player] = nil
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

print(`[LastHost] server ready: {Config.candidateId}, {environment.name}`)
