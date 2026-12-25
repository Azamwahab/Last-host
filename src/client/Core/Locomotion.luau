--!strict
-- Chooses a movement clip from speed and humanoid state. Pure logic.

export type Choice = { clip: "idle" | "walk" | "run" | "jump" | "fall", rate: number }

local Locomotion = {}

local IDLE_BELOW = 0.5
local RUN_ABOVE = 10
local WALK_REFERENCE = 8 -- studs per second at playback rate 1
local RUN_REFERENCE = 16

function Locomotion.choose(speed: number, humanoidState: string): Choice
	if humanoidState == "Jumping" then
		return { clip = "jump", rate = 1 }
	elseif humanoidState == "Freefall" then
		return { clip = "fall", rate = 1 }
	elseif speed < IDLE_BELOW then
		return { clip = "idle", rate = 1 }
	elseif speed < RUN_ABOVE then
		return { clip = "walk", rate = speed / WALK_REFERENCE }
	end
	return { clip = "run", rate = speed / RUN_REFERENCE }
end

return Locomotion
