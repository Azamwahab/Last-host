--!strict
--[[
	Roblox side of CombatService: shot origins, raycasts, rig health and the held weapon
	model. Behavior in the engine is unverified; see PENDING_STUDIO_TESTS.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatService = require("../Core/CombatService")
local HostRegistry = require("../Core/HostRegistry")
local PossessionService = require("../Core/PossessionService")
local RigLookup = require("../Core/RigLookup")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local WeaponModels = require(shared:WaitForChild("WeaponModels"))

type Body = HostRegistry.Body
type Vec = CombatService.Vec

local RobloxCombat = {}

local GRIP = CFrame.new(0, -0.2, 0) -- in the right hand, barrel toward -Z

local function toVec(value: Vector3): Vec
	return { x = value.X, y = value.Y, z = value.Z }
end

local function toVector3(value: Vec): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function rootOf(body: Body): BasePart?
	local model = body.handle :: Model
	local root = model:FindFirstChild("HumanoidRootPart")
	return if model:IsDescendantOf(Workspace) and root and root:IsA("BasePart") then root else nil
end

function RobloxCombat.showHealth(body: Body, health: number)
	local humanoid = (body.handle :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = health
	end
end

--[[
	Puts the equipped weapon's model in the right hand, replacing the one before. The parts
	are weightless and cannot be hit, touched or bumped, so they change neither movement
	nor any ray of the game.
]]
function RobloxCombat.showWeapon(body: Body)
	local model = body.handle :: Model
	local old = model:FindFirstChild(WeaponModels.modelName)
	if old then
		old:Destroy()
	end
	local equipped = body.state.equipped
	local look = if equipped then WeaponModels.models[equipped] else nil
	local hand = model:FindFirstChild("RightHand")
	if not look or not hand or not hand:IsA("BasePart") then
		return
	end
	local weapon = Instance.new("Model")
	weapon.Name = WeaponModels.modelName
	for index, piece in look.parts do
		local offset = GRIP
			* CFrame.new(piece.at[1], piece.at[2], piece.at[3])
			* CFrame.Angles(math.rad(piece.pitch or 0), 0, 0)
		local part = Instance.new("Part")
		part.Name = piece.name
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3])
		part.Color = Color3.fromRGB(piece.color[1], piece.color[2], piece.color[3])
		part.Material = (Enum.Material :: any)[piece.material or "SmoothPlastic"]
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.CFrame = hand.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = weapon
		if index == 1 then
			local at = look.muzzle
			local muzzle = Instance.new("Attachment")
			muzzle.Name = WeaponModels.muzzleName
			muzzle.CFrame = offset:Inverse() * GRIP * CFrame.new(at[1], at[2], at[3])
			muzzle.Parent = part
		end
	end
	weapon.Parent = model
end

function RobloxCombat.newEngine(
	registry: HostRegistry.HostRegistry,
	bodies: PossessionService.Engine,
	bodyIdAttribute: string,
	shotHeight: number
): CombatService.Engine
	local engine = {}

	function engine.shotOrigin(body: Body): Vec?
		local root = rootOf(body)
		return if root then toVec(root.Position + Vector3.new(0, shotHeight, 0)) else nil
	end

	function engine.raycast(shooter: Body, origin: Vec, direction: Vec, range: number): CombatService.Hit?
		local ignore: { Instance } = { shooter.handle }
		for _, body in registry:all() do
			if body.state.health <= 0 then
				table.insert(ignore, body.handle)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		params.IgnoreWater = true
		local result = Workspace:Raycast(toVector3(origin), toVector3(direction) * range, params)
		if not result then
			return nil
		end
		local model, bodyId = RigLookup.find(result.Instance, bodyIdAttribute)
		-- The attribute only locates the body; it must be the rig the registry holds.
		local found = if bodyId then registry:get(bodyId) else nil
		return {
			position = toVec(result.Position),
			distance = result.Distance,
			bodyId = if found and found.handle == model then found.id else nil,
		}
	end

	function engine.hasReach(source: Body, target: Body): boolean
		local from, to = rootOf(source), rootOf(target)
		if not from or not to then
			return false
		end
		local rigs: { Instance } = {}
		for _, body in registry:all() do
			table.insert(rigs, body.handle)
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = rigs
		params.IgnoreWater = true
		params.RespectCanCollide = true
		return Workspace:Raycast(from.Position, to.Position - from.Position, params) == nil
	end

	engine.distance = bodies.distance
	engine.hasLineOfSight = bodies.hasLineOfSight
	engine.showWeapon = RobloxCombat.showWeapon

	return engine
end

return RobloxCombat
