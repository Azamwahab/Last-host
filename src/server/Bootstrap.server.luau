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

-- Players whose client has sent anything: its scripts run.
local heard: { [Player]: boolean } = {}
local lifecycle: RunLifecycle.RunLifecycle

--[[
	The infected and the clock start once a player's client reports that it sees and
	controls its host. A client that runs but never reports is given a limited time, so a
	lost rig cannot block the run. A silent client cannot see anything yet: it is waited for.
]]
local function wake(session: any)
	task.spawn(function()
		local since: { [Player]: number } = {}
		local warned = false
		while lifecycle.session == session and not session:isSpent() do
			for _, player in Players:GetPlayers() do
				if session:phaseOf(player) ~= "Active" then
					continue
				end
				local waited = os.clock() - (since[player] or os.clock())
				since[player] = since[player] or os.clock()
				if session:isReady(player) then
					session:begin()
					return
				elseif waited >= Config.run.clientWait and not warned then
					warned = true
					warn(
						`[LastHost] {player.Name}'s client has not reported ready for {Config.run.clientWait} s`
					)
				end
				if waited >= Config.run.clientWait and heard[player] then
					session:begin()
					return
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
		session.ai:setEnabled(false) -- nobody hunts a player who cannot see yet
		return session :: any
	end,
	populate = function(session)
		return if devTest
			then devTest.populate(session, environment)
			else Encounter.start(session, environment)
	end,
	ready = function(session)
		-- The test bench's fixtures stand still until the encounter is started.
		if not devTest or devTest.startsEncounter() then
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
	heard[player] = true
	lifecycle:request(player, payload)
end)
local queryRemote = remotes:WaitForChild(PossessionProtocol.queryName) :: RemoteEvent
queryRemote.OnServerEvent:Connect(function(player: Player)
	heard[player] = true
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
	heard[player] = nil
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
