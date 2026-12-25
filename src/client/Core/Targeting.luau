--!strict
-- Orders candidates for assisted selection: closest to the aim first. Pure logic.

export type Candidate = {
	id: string,
	angle: number, -- radians between the camera direction and the target
	distance: number,
	visible: boolean, -- on screen and not behind solid geometry
}

local Targeting = {}

-- The current selection is favored slightly so it does not flicker between hosts.
local STICKINESS = math.rad(3)

function Targeting.rank(candidates: { Candidate }, currentId: string?): { string }
	local visible: { Candidate } = {}
	for _, candidate in candidates do
		if candidate.visible then
			table.insert(visible, candidate)
		end
	end
	local function score(candidate: Candidate): number
		return candidate.angle - (if candidate.id == currentId then STICKINESS else 0)
	end
	table.sort(visible, function(a: Candidate, b: Candidate)
		local left, right = score(a), score(b)
		if left ~= right then
			return left < right
		elseif a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.id < b.id
	end)
	local ids: { string } = {}
	for _, candidate in visible do
		table.insert(ids, candidate.id)
	end
	return ids
end

return Targeting
