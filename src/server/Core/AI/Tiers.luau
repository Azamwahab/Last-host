--!strict
-- Picks who gets a limited number of places. Pure logic.

export type Entry = {
	id: string,
	value: number, -- lower comes first; usually a distance in studs
	holds: boolean, -- has a place already
}

local Tiers = {}

-- A newcomer must beat a holder by the margin, so nobody flickers between tiers.
function Tiers.choose(entries: { Entry }, places: number, margin: number): { [string]: boolean }
	local order = table.clone(entries)
	local function rank(entry: Entry): number
		return if entry.holds then entry.value - margin else entry.value
	end
	table.sort(order, function(a: Entry, b: Entry)
		local left, right = rank(a), rank(b)
		return if left == right then a.id < b.id else left < right
	end)
	local chosen: { [string]: boolean } = {}
	for index = 1, math.min(#order, places) do
		chosen[order[index].id] = true
	end
	return chosen
end

return Tiers
