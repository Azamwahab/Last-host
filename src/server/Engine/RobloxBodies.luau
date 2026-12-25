--!strict
--[[
	Roblox implementation of the PossessionService engine interface.

	Documented behavior relied on (creator-docs, checked 2026-12-25):
	- Player.Character can be assigned; CharacterAdded fires soon after.
	- SetNetworkOwner covers the connected assembly, is server-only and fails on anchored parts.
	- Workspace.PlayerCharacterDestroyBehavior can destroy a replaced character. The Rojo
	  projects set it to Disabled, because scripts cannot.
	Actual in-engine results are unverified; see PENDING_STUDIO_TESTS.md.
]]

local Workspace = game:GetService("Workspace")

local Consciousness = require("../Core/Consciousness")
local HostRegistry = require("../Core/HostRegistry")
local PossessionService = require("../Core/PossessionService")

type Body = HostRegistry.Body

local RobloxBodies = {}

local function rigOf(body: Body): (Model?, Humanoid?, BasePart?)
	local model = body.handle :: Model
	if not model:IsDescendantOf(Workspace) then
		return nil, nil, nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return model, model:FindFirstChildOfClass("Humanoid"), if root and root:IsA("BasePart") then root else nil
end

local EYE_ABOVE_ROOT = 1.5 -- used if the head is already gone

local function toVector3(value: Consciousness.Vec): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function toVec(value: Vector3): Consciousness.Vec
	return { x = value.X, y = value.Y, z = value.Z }
end

local function setNetworkOwner(root: BasePart, owner: Player?)
	local allowed, reason = root:CanSetNetworkOwnership()
	if not allowed then
		error(`cannot set network owner: {reason}`)
	end
	root:SetNetworkOwner(owner)
end

function RobloxBodies.newEngine(
	registry: HostRegistry.HostRegistry,
	getPlayer: (consciousnessId: string) -> Player?
): PossessionService.Engine
	local engine = {}

	function engine.isReady(body: Body): boolean
		local _, humanoid, root = rigOf(body)
		return humanoid ~= nil
			and root ~= nil
			and not root.Anchored
			and humanoid.Health > 0
			and humanoid.RigType == Enum.HumanoidRigType.R15
	end

	function engine.distance(source: Body, target: Body): number?
		local _, _, from = rigOf(source)
		local _, _, to = rigOf(target)
		return if from and to then (from.Position - to.Position).Magnitude else nil
	end

	-- Clear if the eye sees the target's head or torso. Host bodies never block.
	local function sees(eye: Vector3, target: Body): boolean
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true
		local rigs: { Instance } = {}
		for _, body in registry:all() do
			table.insert(rigs, body.handle)
		end
		params.FilterDescendantsInstances = rigs

		for _, name in { "Head", "UpperTorso" } do
			local to = (target.handle :: Model):FindFirstChild(name)
			if to and to:IsA("BasePart") then
				if not Workspace:Raycast(eye, to.Position - eye, params) then
					return true
				end
			end
		end
		return false
	end

	function engine.hasLineOfSight(source: Body, target: Body): boolean
		local from = (source.handle :: Model):FindFirstChild("Head")
		return if from and from:IsA("BasePart") then sees(from.Position, target) else false
	end

	-- Read when a host dies, while its rig is still in the world.
	function engine.anchor(body: Body): Consciousness.Anchor?
		local model, _, root = rigOf(body)
		-- NaN fails the comparison as well.
		if not model or not root or not (root.Position.Magnitude < 1e6) then
			return nil
		end
		local head = model:FindFirstChild("Head")
		local eye = if head
				and head:IsA("BasePart")
				and head.Position.Magnitude < 1e6
			then head.Position
			else root.Position + Vector3.new(0, EYE_ABOVE_ROOT, 0)
		return { root = toVec(root.Position), eye = toVec(eye) }
	end

	function engine.distanceFrom(anchor: Consciousness.Anchor, target: Body): number?
		local _, _, to = rigOf(target)
		return if to then (toVector3(anchor.root) - to.Position).Magnitude else nil
	end

	function engine.hasLineOfSightFrom(anchor: Consciousness.Anchor, target: Body): boolean
		return sees(toVector3(anchor.eye), target)
	end

	function engine.attach(consciousnessId: string, body: Body)
		local player = assert(getPlayer(consciousnessId), "player is not in the session")
		local model, humanoid, root = rigOf(body)
		assert(model and humanoid and root, "rig is incomplete or not in Workspace")
		-- Physics first: it is the step most likely to be refused.
		setNetworkOwner(root, player)
		if player.Character ~= model then
			player.Character = model
		end
		assert(player.Character == model, "character assignment did not take effect")
	end

	function engine.detach(body: Body)
		local _, humanoid, root = rigOf(body)
		if humanoid then
			-- The former owner's movement tracks must not keep playing on an idle body.
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, track in animator:GetPlayingAnimationTracks() do
					track:Stop()
				end
			end
		end
		if root then
			setNetworkOwner(root, nil)
		end
	end

	function engine.release(consciousnessId: string)
		local player = getPlayer(consciousnessId)
		if player then
			player.Character = nil
		end
	end

	return engine
end

return RobloxBodies
