--!strict
--[[
	Local presentation of AI rigs: movement clips and the infected attack wind-up. The
	server decides what happens; this only shows it. Unverified in the engine.
]]

local Movement = require("./Movement")
local NpcPresentation = require("../Core/NpcPresentation")

local OUTLINE = Color3.fromRGB(235, 150, 60) -- warm, so it is not read as possession
local ARM_RAISE = math.rad(85)

export type Settings = {
	maxDistance: number,
	maxAnimated: number,
	maxAttackOutlines: number,
	walkerAnimationRate: number,
}

export type Attributes = { controlled: string, phase: string }

local NpcView = {}
NpcView.__index = NpcView

type Attack = { outline: Highlight, joints: { [Motor6D]: CFrame } }

type Fields = {
	_ids: Movement.Ids,
	_settings: Settings,
	_attributes: Attributes,
	_movers: { [Model]: Movement.Movement },
	_attacks: { [Model]: Attack },
}
export type NpcView = typeof(setmetatable({} :: Fields, NpcView))

function NpcView.new(ids: Movement.Ids, settings: Settings, attributes: Attributes): NpcView
	return setmetatable(
		{
			_ids = ids,
			_settings = settings,
			_attributes = attributes,
			_movers = {},
			_attacks = {},
		} :: Fields,
		NpcView
	)
end

local function endAttack(self: NpcView, model: Model)
	local attack = self._attacks[model]
	if attack then
		self._attacks[model] = nil
		attack.outline:Destroy()
		for joint, original in attack.joints do
			joint.C0 = original
		end
	end
end

local function beginAttack(self: NpcView, model: Model, reducedMotion: boolean)
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = OUTLINE
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model
	local joints: { [Motor6D]: CFrame } = {}
	if not reducedMotion then
		for _, side in { "Right", "Left" } do
			local arm = model:FindFirstChild(side .. "UpperArm")
			local joint = arm and arm:FindFirstChild(side .. "Shoulder")
			if joint and joint:IsA("Motor6D") then
				joints[joint] = joint.C0
				joint.C0 *= CFrame.Angles(ARM_RAISE, 0, 0)
			end
		end
	end
	self._attacks[model] = { outline = outline, joints = joints }
end

local function drop(self: NpcView, model: Model)
	local mover = self._movers[model]
	if mover then
		self._movers[model] = nil
		mover:update(nil)
	end
	endAttack(self, model)
end

-- own is the player's character: it is never animated here. limit lowers maxAnimated.
function NpcView.update(self: NpcView, hosts: Instance?, own: Model?, reducedMotion: boolean, limit: number)
	local camera = workspace.CurrentCamera
	local rigs: { NpcPresentation.Rig } = {}
	for _, model in if hosts and camera then hosts:GetChildren() else {} do
		local root = model:FindFirstChild("HumanoidRootPart")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if model:IsA("Model") and root and root:IsA("BasePart") and humanoid and camera then
			table.insert(rigs, {
				id = model,
				aiControlled = model:GetAttribute(self._attributes.controlled) == true,
				own = model == own,
				alive = humanoid.Health > 0,
				distance = (root.Position - camera.CFrame.Position).Magnitude,
			})
		end
	end
	local plan =
		NpcPresentation.plan(rigs, self._settings.maxDistance, math.min(limit, self._settings.maxAnimated))

	-- Release first, so a body that changed hands is free before anything else uses it.
	for model in self._movers do
		if not plan[model] then
			drop(self, model)
		end
	end
	for model in plan do
		local mover = self._movers[model]
		if not mover then
			mover = Movement.new(self._ids)
			self._movers[model] = mover
		end
		local classId = model:GetAttribute("HostClass") :: string?
		mover:update(model, NpcPresentation.rateFor(classId, self._settings.walkerAnimationRate), true)

		local windup = model:GetAttribute(self._attributes.phase) == "windup"
		if windup and not self._attacks[model] then
			local showing = 0
			for _ in self._attacks do
				showing += 1
			end
			if showing < self._settings.maxAttackOutlines then
				beginAttack(self, model, reducedMotion)
			end
		elseif not windup then
			endAttack(self, model)
		end
	end
end

return NpcView
