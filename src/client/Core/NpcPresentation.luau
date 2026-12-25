--!strict
-- Which AI rigs this client animates, and how fast. Pure logic.

export type Rig = { id: any, aiControlled: boolean, own: boolean, alive: boolean, distance: number }

local NpcPresentation = {}

--[[
	The nearest living AI rigs, up to the limit. The player's own character is never
	included, so two animation controllers cannot drive one body.
]]
function NpcPresentation.plan(rigs: { Rig }, maxDistance: number, maxCount: number): { [any]: boolean }
	local eligible: { Rig } = {}
	for _, rig in rigs do
		if rig.aiControlled and not rig.own and rig.alive and rig.distance <= maxDistance then
			table.insert(eligible, rig)
		end
	end
	table.sort(eligible, function(a: Rig, b: Rig)
		return a.distance < b.distance
	end)
	local chosen: { [any]: boolean } = {}
	for index = 1, math.min(#eligible, maxCount) do
		chosen[eligible[index].id] = true
	end
	return chosen
end

-- Playback scale: infected move with a slower, heavier rhythm.
function NpcPresentation.rateFor(classId: string?, walkerRate: number): number
	return if classId == "Walker" then walkerRate else 1
end

return NpcPresentation
