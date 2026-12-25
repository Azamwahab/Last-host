--!strict
-- The live test-arena encounter: a few survivors against a group of Walkers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameSession = require("./GameSession")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))

local Encounter = {}

local function toPosition(value: { number }): Vector3
	return Vector3.new(value[1], value[2], value[3])
end

-- Yields while rigs are created.
function Encounter.start(session: GameSession.GameSession)
	for _, entry in Config.encounter.humans do
		session:spawnHost(entry.classId, toPosition(entry.position))
	end
	for _, position in Config.encounter.walkers do
		session:spawnHost("Walker", toPosition(position))
	end
end

return Encounter
