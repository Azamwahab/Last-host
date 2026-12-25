--!strict
--[[
	Applies a decoration tier to the map and the rigs, on this client only. It hides small
	parts that nothing can collide with or hit, and keeps only the nearest lamps lit.
	Unverified in the engine.
]]

local VisualQuality = require("../Core/VisualQuality")

local SMALL_VOLUME = 0.5 -- cubic studs
local INTERVAL = 0.5

export type TierSettings = { details: boolean, shadows: boolean, lights: number }

local SceneDetail = {}
SceneDetail.__index = SceneDetail

type Lamp = { light: Light, position: Vector3, shadows: boolean }
type Fields = {
	_mapName: string,
	_details: { BasePart }?, -- nil until the map has loaded
	_lamps: { Lamp },
	_applied: VisualQuality.Tier?,
	_dressed: { [Instance]: boolean },
	_nextAt: number,
}
export type SceneDetail = typeof(setmetatable({} :: Fields, SceneDetail))

function SceneDetail.new(mapName: string): SceneDetail
	return setmetatable(
		{
			_mapName = mapName,
			_details = nil,
			_lamps = {},
			_applied = nil,
			_dressed = setmetatable({}, { __mode = "k" }) :: any,
			_nextAt = 0,
		} :: Fields,
		SceneDetail
	)
end

local function collect(self: SceneDetail): { BasePart }
	local details: { BasePart } = {}
	local map = workspace:FindFirstChild(self._mapName)
	for _, item in if map then map:GetDescendants() else {} do
		if item:IsA("Light") then
			local holder = item.Parent
			if item.Enabled and holder and holder:IsA("BasePart") then
				table.insert(
					self._lamps,
					{ light = item, position = holder.Position, shadows = item.Shadows }
				)
			end
		elseif
			item:IsA("BasePart")
			and not item.CanCollide
			and not item.CanQuery
			and item.Transparency < 1
		then
			local size = item.Size
			if size.X * size.Y * size.Z < SMALL_VOLUME and #item:GetChildren() == 0 then
				table.insert(details, item)
			end
		end
	end
	self._details = details
	return details
end

-- Call regularly; it does nothing between its own intervals.
function SceneDetail.update(
	self: SceneDetail,
	now: number,
	tier: VisualQuality.Tier,
	settings: TierSettings,
	hosts: Instance?
)
	local camera = workspace.CurrentCamera
	if now < self._nextAt or not camera or not game:IsLoaded() then
		return
	end
	self._nextAt = now + INTERVAL
	local details = self._details or collect(self)
	local hidden = if settings.details then 0 else 1

	if self._applied ~= tier then
		self._applied = tier
		for _, item in details do
			item.LocalTransparencyModifier = hidden
		end
		for _, lamp in self._lamps do
			lamp.light.Shadows = lamp.shadows and settings.shadows
		end
		table.clear(self._dressed)
	end

	for _, model in if hosts then hosts:GetChildren() else {} do
		if not self._dressed[model] then
			self._dressed[model] = true
			for _, item in model:GetDescendants() do
				if item:IsA("BasePart") and item:GetAttribute("Small") then
					item.LocalTransparencyModifier = hidden
				end
			end
		end
	end

	local distances: { [any]: number } = {}
	for _, lamp in self._lamps do
		distances[lamp] = (lamp.position - camera.CFrame.Position).Magnitude
	end
	local lit = VisualQuality.nearest(distances, settings.lights)
	for _, lamp in self._lamps do
		lamp.light.Enabled = lit[lamp] == true
	end
end

return SceneDetail
