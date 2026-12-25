--!strict
--[[
	Fills a session from its environment: a few survivors among many infected. The
	infected are there from the start, and a cleared place stays cleared.
]]

local Environment = require("./Environment")
local GameSession = require("./GameSession")
local Population = require("./Core/Population")

local Encounter = {}

local LOADING_INTERVAL = 0.1

-- Yields until everyone near the player has a rig, making only a few per step. Returns
-- whether there are any.
function Encounter.fill(session: GameSession.GameSession, population: Population.Population): boolean
	repeat
		local started = population:update(true)
		task.wait(LOADING_INTERVAL)
	until session:isOver() or (started == 0 and not population:isStarting())
	return not session:isOver() and population:counts().active > 0
end

--[[
	Yields while rigs are created, and stops early if the session ends meanwhile. Returns
	whether there is a fight at all: a few missing rigs are tolerated, no infected are not.
]]
function Encounter.start(session: GameSession.GameSession, environment: Environment.Environment): boolean
	for _, start in environment.humans do
		if session:isOver() then
			return false
		end
		session:spawnHost(start.classId, start.position, { facing = start.facing })
	end
	if not environment.usesPopulation then
		local infected = 0
		for _, start in environment.infected do
			if session:isOver() then
				return false
			end
			if session:spawnHost(start.classId, start.position, { facing = start.facing }) then
				infected += 1
			end
		end
		return infected > 0
	end

	return Encounter.fill(session, session:startPopulation(environment.infected))
end

return Encounter
