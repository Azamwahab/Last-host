--!strict
-- Creates standard R15 host rigs. Every body, including the starting one, comes from here,
-- so the rig type does not depend on the experience's avatar settings.

local Players = game:GetService("Players")

local HostFactory = {}

local MAX_ATTEMPTS = 3
local RETRY_DELAY = 1

-- Flat placeholder colors that tell roles apart. Outfits arrive with P2-VISUAL-01.
local CLOTHING: { [string]: Color3 } = {
	Civilian = Color3.fromRGB(150, 120, 90),
	PoliceOfficer = Color3.fromRGB(45, 65, 110),
	Soldier = Color3.fromRGB(85, 95, 60),
	Walker = Color3.fromRGB(70, 62, 58), -- placeholder infected: dull clothing, grey-green skin
}
local INFECTED_SKIN = Color3.fromRGB(128, 146, 112)
local SKIN = Color3.fromRGB(200, 160, 130)

local function describe(classId: string): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	local clothing = CLOTHING[classId] or CLOTHING.Civilian
	local skin = if classId == "Walker" then INFECTED_SKIN else SKIN
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = clothing
	description.LeftLegColor = clothing
	description.RightLegColor = clothing
	return description
end

-- A slight stoop and head tilt so infected read differently at a distance.
local function slouch(model: Model)
	local offsets = {
		{ part = "UpperTorso", joint = "Waist", angle = CFrame.Angles(math.rad(-12), 0, 0) },
		{ part = "Head", joint = "Neck", angle = CFrame.Angles(math.rad(-6), 0, math.rad(10)) },
	}
	for _, offset in offsets do
		local part = model:FindFirstChild(offset.part)
		local joint = part and part:FindFirstChild(offset.joint)
		if joint and joint:IsA("Motor6D") then
			joint.C0 *= offset.angle
		end
	end
end

-- Yields. Returns nil if a valid R15 rig could not be created.
function HostFactory.create(
	classId: string,
	health: number,
	maxHealth: number,
	position: Vector3,
	parent: Instance
): Model?
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function(): Model
			return Players:CreateHumanoidModelFromDescriptionAsync(
				describe(classId),
				Enum.HumanoidRigType.R15
			)
		end)
		if ok then
			local model = result :: Model
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local root = model:FindFirstChild("HumanoidRootPart")
			if humanoid and root and humanoid.RigType == Enum.HumanoidRigType.R15 then
				model.Name = classId
				model:SetAttribute("HostClass", classId)
				-- The client drives movement animation, and health must not regenerate.
				for _, name in { "Animate", "Health" } do
					local extra = model:FindFirstChild(name)
					if extra and extra:IsA("BaseScript") then
						extra:Destroy()
					end
				end
				if not humanoid:FindFirstChildOfClass("Animator") then
					Instance.new("Animator").Parent = humanoid
				end
				-- The HUD shows host information; no overhead names or health bars.
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				humanoid.BreakJointsOnDeath = false
				humanoid.MaxHealth = maxHealth
				humanoid.Health = health
				if classId == "Walker" then
					slouch(model)
				end
				model:PivotTo(CFrame.new(position))
				model.Parent = parent
				return model
			end
			model:Destroy()
			warn(`[LastHost] created rig for {classId} is not a complete R15 rig`)
			return nil
		end
		warn(`[LastHost] rig creation attempt {attempt} failed: {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	return nil
end

return HostFactory
