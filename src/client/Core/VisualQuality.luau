--!strict
--[[
	Which decoration tier this client shows. Pure logic. It starts from the kind of device
	and drops to Low once if frames stay slow; it never goes back up by itself, so the
	picture does not flicker. Tiers change decoration only, see Config.visualQuality.
]]

export type Tier = "High" | "Low"
export type Settings = { slowFrame: number, slowSeconds: number }

local LONGEST = 0.25 -- a pause such as a hidden window is not a slow frame

local VisualQuality = {}
VisualQuality.__index = VisualQuality

type Fields = { tier: Tier, _settings: Settings, _average: number, _slowFor: number }
export type VisualQuality = typeof(setmetatable({} :: Fields, VisualQuality))

function VisualQuality.new(settings: Settings, start: Tier): VisualQuality
	return setmetatable(
		{ tier = start, _settings = settings, _average = 0, _slowFor = 0 } :: Fields,
		VisualQuality
	)
end

-- Call every frame. True when the tier has just changed.
function VisualQuality.frame(self: VisualQuality, delta: number): boolean
	if self.tier == "Low" or delta > LONGEST then
		return false
	end
	self._average += (delta - self._average) * math.min(1, delta * 2)
	if self._average <= self._settings.slowFrame then
		self._slowFor = 0
		return false
	end
	self._slowFor += delta
	if self._slowFor < self._settings.slowSeconds then
		return false
	end
	self.tier = "Low"
	return true
end

-- The keys with the smallest distances, up to the limit.
function VisualQuality.nearest(distances: { [any]: number }, limit: number): { [any]: boolean }
	local order: { any } = {}
	for key in distances do
		table.insert(order, key)
	end
	table.sort(order, function(a: any, b: any)
		return distances[a] < distances[b]
	end)
	local chosen: { [any]: boolean } = {}
	for index = 1, math.min(#order, limit) do
		chosen[order[index]] = true
	end
	return chosen
end

return VisualQuality
