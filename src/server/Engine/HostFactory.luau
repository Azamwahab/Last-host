--!strict
--[[
	Creates standard R15 host rigs. Every body, including the starting one, comes from here,
	so the rig type does not depend on the experience's avatar settings.

	Each look is built once and then cloned, so a crowd does not ask the engine for a new
	rig per body. Outfit parts are weightless and cannot be hit, touched or bumped: the
	standard limbs alone decide movement, hits and sight.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Appearance = require(shared:WaitForChild("Appearance"))

export type Request = {
	classId: string,
	look: Appearance.Look,
	health: number,
	maxHealth: number,
	position: Vector3,
	facing: number, -- degrees
	parent: Instance,
}

local HostFactory = {}

local MAX_ATTEMPTS = 3
local RETRY_DELAY = 1
local SHARE_SECONDS = 10 -- how long to wait for somebody else making the same look
local HEAD = Vector3.new(1.2, 1.2, 1.2) -- the visible size of a standard R15 head, whatever its part says

local templates: { [string]: Model } = {}
local building: { [string]: number } = {}

local function toColor(value: Appearance.Color): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function describe(look: Appearance.Look): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = toColor(look.skin)
	description.LeftArmColor = toColor(look.shirt)
	description.RightArmColor = toColor(look.shirt)
	description.TorsoColor = toColor(look.shirt)
	description.LeftLegColor = toColor(look.trousers)
	description.RightLegColor = toColor(look.trousers)
	-- Only approved asset IDs belong here; every look leaves them out for now.
	local clothing: Appearance.Clothing = look.clothing or {}
	description.Shirt = clothing.shirt or 0
	description.Pants = clothing.pants or 0
	description.Face = clothing.face or 0
	return description
end

local function paint(model: Model, look: Appearance.Look)
	local colors: { [string]: Appearance.Color } = {
		LowerArm = look.sleeves or look.skin,
		Hand = look.gloves or look.skin,
		Foot = look.boots,
	}
	for name, color in colors do
		for _, side in { "Left", "Right" } do
			local limb = model:FindFirstChild(side .. name)
			if limb and limb:IsA("BasePart") then
				limb.Color = toColor(color)
			end
		end
	end
	local hips = model:FindFirstChild("LowerTorso")
	if hips and hips:IsA("BasePart") then
		hips.Color = toColor(look.trousers)
	end
end

-- Dresses the rig in the parts of its look.
local function dress(model: Model, look: Appearance.Look)
	local outfit = Instance.new("Folder")
	outfit.Name = Appearance.outfitName
	for _, piece in look.pieces do
		local limb = model:FindFirstChild(piece.limb)
		if not limb or not limb:IsA("BasePart") then
			continue
		end
		local base = if piece.limb == "Head" then HEAD else limb.Size
		local at, turn, scale = piece.offset or { 0, 0, 0 }, piece.turn or { 0, 0, 0 }, piece.scale
		local offset = CFrame.new(at[1] * base.X / 2, at[2] * base.Y / 2, at[3] * base.Z / 2)
			* CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
		local part = Instance.new("Part")
		part.Name = piece.name
		part.Size = Vector3.new(base.X * scale[1], base.Y * scale[2], base.Z * scale[3])
		part.Color = toColor(piece.color)
		part.Material = (Enum.Material :: any)[piece.material or "SmoothPlastic"]
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.CFrame = limb.CFrame * offset
		if piece.small then
			part:SetAttribute("Small", true) -- the Low visual tier may hide it
		end
		local weld = Instance.new("Weld")
		weld.Part0 = limb
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = outfit
	end
	outfit.Parent = model
end

-- The way an infected stands, so it reads differently from afar.
local function pose(model: Model, posture: { [string]: { number } })
	local limbs = {
		Waist = "UpperTorso",
		Neck = "Head",
		RightShoulder = "RightUpperArm",
		LeftShoulder = "LeftUpperArm",
	}
	for name, angles in posture do
		local limb = model:FindFirstChild(limbs[name] or "")
		local joint = limb and limb:FindFirstChild(name)
		if joint and joint:IsA("Motor6D") then
			joint.C0 *= CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
		end
	end
end

-- Yields. Returns nil if a valid R15 rig could not be created.
local function build(look: Appearance.Look): Model?
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function(): Model
			return Players:CreateHumanoidModelFromDescriptionAsync(describe(look), Enum.HumanoidRigType.R15)
		end)
		if ok then
			local model = result :: Model
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local root = model:FindFirstChild("HumanoidRootPart")
			if not humanoid or not root or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
				model:Destroy()
				warn(`[LastHost] created rig for {look.id} is not a complete R15 rig`)
				return nil
			end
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
			local head = model:FindFirstChild("Head")
			local face = head and head:FindFirstChildOfClass("Decal")
			if look.infected and face and not (look.clothing and look.clothing.face) then
				face:Destroy() -- the default smile; the look brings its own face
			end
			paint(model, look)
			dress(model, look)
			if look.posture then
				pose(model, look.posture)
			end
			model:SetAttribute(Appearance.attribute, look.id)
			return model
		end
		warn(`[LastHost] rig creation attempt {attempt} for {look.id} failed: {result}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end
	return nil
end

local function template(look: Appearance.Look): Model?
	while not templates[look.id] do
		local since = building[look.id]
		if since and os.clock() - since < SHARE_SECONDS then
			task.wait(0.05)
			continue
		end
		local started = os.clock()
		building[look.id] = started
		local model = build(look)
		if building[look.id] == started then
			building[look.id] = nil
		end
		if not model then
			return nil
		elseif templates[look.id] then
			model:Destroy() -- somebody else was faster
		else
			templates[look.id] = model
		end
	end
	return templates[look.id]
end

-- Yields the first time a look is used. Returns nil if its rig could not be created.
function HostFactory.create(request: Request): Model?
	local source = template(request.look)
	if not source then
		return nil
	end
	local model = source:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	model.Name = request.classId
	model:SetAttribute("HostClass", request.classId)
	humanoid.MaxHealth = request.maxHealth
	humanoid.Health = request.health
	model:PivotTo(CFrame.new(request.position) * CFrame.Angles(0, math.rad(request.facing), 0))
	model.Parent = request.parent
	return model
end

return HostFactory
