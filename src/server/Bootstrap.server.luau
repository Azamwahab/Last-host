--!strict
-- Foundation bootstrap: validates config and the fixture. No gameplay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))
local ConfigValidator = require(shared:WaitForChild("ConfigValidator"))

local errors = ConfigValidator.validate(Config)
assert(#errors == 0, "[LastHost] invalid config: " .. table.concat(errors, "; "))

local fixture = workspace:FindFirstChild(Config.fixture.name)
assert(fixture, "[LastHost] test fixture is missing from Workspace")
assert(fixture:FindFirstChild(Config.fixture.spawnName), "[LastHost] safe spawn is missing")

local markers = fixture:FindFirstChild(Config.fixture.markerFolderName)
assert(markers, "[LastHost] marker folder is missing")
for _, name in Config.fixture.markerNames do
	assert(markers:FindFirstChild(name), "[LastHost] marker is missing: " .. name)
end

-- The avatar rig type is a Studio game setting, not part of the source tree.
local function checkRig(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") and humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn("[LastHost] character is not R15; set Game Settings > Avatar > R15")
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(checkRig)
	if player.Character then
		task.spawn(checkRig, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

print(`[LastHost] server ready: {Config.candidateId}`)
