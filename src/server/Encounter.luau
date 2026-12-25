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

-- Yields while rigs are created, and stops early if the session ends meanwhile. Returns
-- whether there is a fight at all: a few missing rigs are tolerated, no Walkers are not.
function Encounter.start(session: GameSession.GameSession): boolean
	local walkers = 0
	for _, entry in Config.encounter.humans do
		if session:isOver() then
			return false
		end
		session:spawnHost(entry.classId, toPosition(entry.position))
	end
	for _, position in Config.encounter.walkers do
		if session:isOver() then
			return false
		end
		if session:spawnHost("Walker", toPosition(position)) then
			walkers += 1
		end
	end
	return walkers > 0
end

return Encounter
