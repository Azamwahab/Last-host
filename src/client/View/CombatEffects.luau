--!strict
-- Short, local presentation of shots the client fired. Hits come from the server.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Recoil = require("../Core/Recoil")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local WeaponModels = require(shared:WaitForChild("WeaponModels"))

local TRACER = Color3.fromRGB(255, 220, 150)
local IMPACT = Color3.fromRGB(218, 221, 216)
local FLASH_SECONDS = 0.05
local TRACER_SECONDS = 0.05
local IMPACT_SECONDS = 0.12

local CombatEffects = {}
CombatEffects.__index = CombatEffects

type Fields = { _recoil: Recoil.Recoil }
export type CombatEffects = typeof(setmetatable({} :: Fields, CombatEffects))

local function muzzleOf(model: Model?): Attachment?
	local weapon = model and model:FindFirstChild(WeaponModels.modelName)
	local muzzle = weapon and weapon:FindFirstChild(WeaponModels.muzzleName, true)
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

local function speck(position: Vector3, size: number, color: Color3, lifetime: number): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = workspace.CurrentCamera
	Debris:AddItem(part, lifetime)
	return part
end

-- canKick is false while something else owns the camera.
function CombatEffects.new(canKick: () -> boolean): CombatEffects
	local self = setmetatable({ _recoil = Recoil.new() } :: Fields, CombatEffects)
	RunService:BindToRenderStep("LastHostRecoil", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local pitch = self._recoil:step(dt)
		local camera = workspace.CurrentCamera
		if pitch ~= 0 and camera and canKick() then
			camera.CFrame *= CFrame.Angles(math.rad(pitch), 0, 0)
		end
	end)
	return self
end

function CombatEffects.shot(self: CombatEffects, model: Model?, kickDegrees: number, reducedMotion: boolean)
	if reducedMotion then
		return -- no flash and no camera kick
	end
	self._recoil:kick(kickDegrees)
	local muzzle = muzzleOf(model)
	if muzzle then
		speck(muzzle.WorldPosition, 0.35, TRACER, FLASH_SECONDS)
	end
end

-- A shot fired by an AI host: muzzle, tracers and impacts only, no local feedback.
function CombatEffects.npcShot(
	self: CombatEffects,
	model: Model?,
	shots: { any },
	reducedMotion: boolean,
	maxDistance: number
)
	local muzzle = muzzleOf(model)
	local camera = workspace.CurrentCamera
	if
		not muzzle
		or not camera
		or (muzzle.WorldPosition - camera.CFrame.Position).Magnitude > maxDistance
	then
		return
	end
	if not reducedMotion then
		speck(muzzle.WorldPosition, 0.35, TRACER, FLASH_SECONDS)
	end
	self:result(model, shots)
end

function CombatEffects.result(_self: CombatEffects, model: Model?, shots: { any })
	local muzzle = muzzleOf(model)
	for _, shot in shots do
		local from = if muzzle
			then muzzle.WorldPosition
			else Vector3.new(shot.from.x, shot.from.y, shot.from.z)
		local to = Vector3.new(shot.to.x, shot.to.y, shot.to.z)
		local start = Instance.new("Attachment")
		start.Position = from
		start.Parent = workspace.Terrain
		local finish = Instance.new("Attachment")
		finish.Position = to
		finish.Parent = workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Attachment0 = start
		beam.Attachment1 = finish
		beam.Color = ColorSequence.new(TRACER)
		beam.Transparency = NumberSequence.new(0.5)
		beam.Width0 = 0.08
		beam.Width1 = 0.08
		beam.FaceCamera = true
		beam.Parent = start
		Debris:AddItem(start, TRACER_SECONDS)
		Debris:AddItem(finish, TRACER_SECONDS)
		if shot.hit then
			speck(to, 0.25, IMPACT, IMPACT_SECONDS)
		end
	end
end

return CombatEffects
