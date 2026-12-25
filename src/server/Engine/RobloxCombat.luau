--!strict
--[[
	Roblox side of CombatService: shot origins, raycasts, rig health and placeholder
	weapons. Behavior in the engine is unverified; see PENDING_STUDIO_TESTS.md.
]]

local Workspace = game:GetService("Workspace")

local CombatService = require("../Core/CombatService")
local HostRegistry = require("../Core/HostRegistry")
local PossessionService = require("../Core/PossessionService")
local RigLookup = require("../Core/RigLookup")

type Body = HostRegistry.Body
type Vec = CombatService.Vec

local RobloxCombat = {}

local WEAPON_NAME = "PlaceholderWeapon"
local WEAPON_COLOR = Color3.fromRGB(35, 36, 38)
local SIZES: { [string]: Vector3 } = {
	Pistol = Vector3.new(0.25, 0.4, 0.9),
	AssaultRifle = Vector3.new(0.3, 0.5, 2.6),
	Shotgun = Vector3.new(0.35, 0.35, 3),
}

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

-- A plain block held in the right hand. Final weapon art belongs to P2-VISUAL-01.
function RobloxCombat.showWeapon(body: Body)
	local model = body.handle :: Model
	local old = model:FindFirstChild(WEAPON_NAME)
	if old then
		old:Destroy()
	end
	local equipped = body.state.equipped
	local size = if equipped then SIZES[equipped] else nil
	local hand = model:FindFirstChild("RightHand")
	if not size or not hand or not hand:IsA("BasePart") then
		return
	end
	local part = Instance.new("Part")
	part.Name = WEAPON_NAME
	part.Size = size
	part.Color = WEAPON_COLOR
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = hand.CFrame * CFrame.new(0, -0.2, -size.Z / 2 + 0.3)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -size.Z / 2)
	muzzle.Parent = part
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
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
