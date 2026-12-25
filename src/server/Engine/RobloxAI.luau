--!strict
--[[
	Roblox side of the AI director: movement, facing, sight and path computation for
	server-owned rigs. Behaviour in the engine is unverified; see PENDING_STUDIO_TESTS.md.
]]

local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local CombatService = require("../Core/CombatService")
local Director = require("../Core/AI/Director")
local HostRegistry = require("../Core/HostRegistry")
local Navigator = require("../Core/AI/Navigator")
local PossessionService = require("../Core/PossessionService")
local Vec = require("../Core/AI/Vec")

type Body = HostRegistry.Body

local RobloxAI = {}

local AGENT = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 }
local FEET = Vector3.new(3, 3, 1) -- swept to test for a straight way through

local function rig(body: Body): (Humanoid?, BasePart?)
	local model = body.handle :: Model
	if not model:IsDescendantOf(Workspace) then
		return nil, nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return model:FindFirstChildOfClass("Humanoid"), if root and root:IsA("BasePart") then root else nil
end

local function toVector3(value: Vec.Vec): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

function RobloxAI.newEngine(
	hosts: Instance,
	combat: CombatService.Engine,
	bodies: PossessionService.Engine,
	playerWalkSpeed: number,
	attributes: { controlled: string, phase: string }
): Director.Engine
	local engine = {}

	function engine.position(body: Body): Vec.Vec?
		local _, root = rig(body)
		if not root then
			return nil
		end
		local position = root.Position
		return { x = position.X, y = position.Y, z = position.Z }
	end

	function engine.moveTo(body: Body, point: Vec.Vec, speed: number)
		local humanoid = rig(body)
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.WalkSpeed = speed
			humanoid:MoveTo(toVector3(point))
		end
	end

	function engine.stop(body: Body)
		local humanoid, root = rig(body)
		if humanoid and root then
			-- Clear the walk goal as well, so it cannot resume under a new owner.
			humanoid:MoveTo(root.Position)
			humanoid:Move(Vector3.zero)
		end
	end

	function engine.jump(body: Body)
		local humanoid = rig(body)
		if humanoid then
			humanoid.Jump = true
		end
	end

	function engine.face(body: Body, point: Vec.Vec)
		local humanoid, root = rig(body)
		if humanoid and root then
			local flat = Vector3.new(point.x, root.Position.Y, point.z)
			if (flat - root.Position).Magnitude > 0.5 then
				humanoid.AutoRotate = false
				root.CFrame = CFrame.lookAt(root.Position, flat)
			end
		end
	end

	function engine.setControlled(body: Body, controlled: boolean)
		local model = body.handle :: Model
		model:SetAttribute(attributes.controlled, controlled)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid and not controlled then
			humanoid.WalkSpeed = playerWalkSpeed
			humanoid.AutoRotate = true
			humanoid.Jump = false
		end
	end

	function engine.setPhase(body: Body, phase: string?)
		(body.handle :: Model):SetAttribute(attributes.phase, phase)
	end

	engine.lineOfSight = bodies.hasLineOfSight

	-- Whether a shot from here would reach the target first: not a wall, not a friend.
	function engine.lineOfFire(source: Body, target: Body): boolean
		local origin = combat.shotOrigin(source)
		local aim = engine.position(target)
		if not origin or not aim then
			return false
		end
		local offset = toVector3(aim) - Vector3.new(origin.x, origin.y, origin.z)
		if offset.Magnitude < 0.5 then
			return true
		end
		local unit = offset.Unit
		local hit =
			combat.raycast(source, origin, { x = unit.X, y = unit.Y, z = unit.Z }, offset.Magnitude + 2)
		return hit ~= nil and hit.bodyId == target.id
	end

	function engine.clearPath(body: Body, goal: Vec.Vec): boolean
		local _, root = rig(body)
		if not root then
			return false
		end
		local from = root.Position - Vector3.new(0, 0.5, 0)
		local offset = Vector3.new(goal.x - from.X, 0, goal.z - from.Z)
		if offset.Magnitude < 0.5 then
			return true
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { hosts }
		params.IgnoreWater = true
		params.RespectCanCollide = true
		return Workspace:Blockcast(CFrame.lookAt(from, from + offset), FEET, offset, params) == nil
	end

	function engine.computePath(body: Body, goal: Vec.Vec, done: ({ Navigator.Waypoint }?) -> ())
		local _, root = rig(body)
		if not root then
			done(nil)
			return
		end
		local from = root.Position
		task.spawn(function()
			local ok, result = pcall(function(): { Navigator.Waypoint }?
				local path = PathfindingService:CreatePath(AGENT)
				path:ComputeAsync(from, toVector3(goal))
				if path.Status ~= Enum.PathStatus.Success then
					return nil
				end
				local waypoints: { Navigator.Waypoint } = {}
				for _, waypoint in path:GetWaypoints() do
					local position = waypoint.Position
					table.insert(waypoints, {
						x = position.X,
						y = position.Y,
						z = position.Z,
						jump = waypoint.Action == Enum.PathWaypointAction.Jump,
					})
				end
				return waypoints
			end)
			if not ok then
				warn(`[LastHost] path computation failed: {result}`)
			end
			done(if ok then result else nil)
		end)
	end

	return engine
end

return RobloxAI
