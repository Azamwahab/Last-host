--!strict
-- Foundation client entry. P0 keeps the default Roblox camera and controls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))

print(`[LastHost] client ready: {Config.candidateId}`)
