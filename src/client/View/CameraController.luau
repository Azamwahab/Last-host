--!strict
--[[
	Applies CameraTransition to the real camera. It only moves the camera, never a body.
	Outside a transfer the default Roblox camera stays in charge.

	Without a host the default camera orbits a fixed point where the last one died. The
	player can look around and zoom within the usual limits, but cannot travel, and nothing
	depends on the dead rig.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraTransition = require("../Core/CameraTransition")

export type Settings = {
	shoulderOffset: number,
	minZoom: number,
	maxZoom: number,
	turnDuration: number,
}

local CameraController = {}
CameraController.__index = CameraController

local BINDING = "LastHostCameraTransition"
local TURN_BINDING = "LastHostCameraTurn"
local EYE_HEIGHT = Vector3.new(0, 1.5, 0)
local WALL_GAP = 0.5

type Fields = {
	_transition: CameraTransition.CameraTransition,
	_settings: Settings,
	_findModel: (bodyId: string) -> Model?,
	_hosts: () -> Instance?,
	_from: CFrame,
	_zoom: number,
	_bound: boolean,
	_anchorPart: Part?,
	_anchored: boolean,
	_turning: boolean,
}
export type CameraController = typeof(setmetatable({} :: Fields, CameraController))

local function camera(): Camera
	return workspace.CurrentCamera :: Camera
end

local function partsOf(model: Model?): (Humanoid?, BasePart?)
	if not model then
		return nil, nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return model:FindFirstChildOfClass("Humanoid"), if root and root:IsA("BasePart") then root else nil
end

function CameraController.new(
	transition: CameraTransition.CameraTransition,
	settings: Settings,
	findModel: (bodyId: string) -> Model?,
	hosts: () -> Instance?
): CameraController
	return setmetatable(
		{
			_transition = transition,
			_settings = settings,
			_findModel = findModel,
			_hosts = hosts,
			_from = CFrame.identity,
			_zoom = settings.minZoom,
			_bound = false,
			_anchorPart = nil,
			_anchored = false,
			_turning = false,
		} :: Fields,
		CameraController
	)
end

local function capture(self: CameraController)
	local view = camera()
	self._from = view.CFrame
	self._zoom = math.clamp(
		(view.CFrame.Position - view.Focus.Position).Magnitude,
		self._settings.minZoom,
		self._settings.maxZoom
	)
end

local function stopTurn(self: CameraController)
	if self._turning then
		self._turning = false
		RunService:UnbindFromRenderStep(TURN_BINDING)
	end
end

-- Follows a living host, which ends any orbit around a dead one.
function CameraController.subject(self: CameraController, model: Model?)
	local humanoid = partsOf(model)
	if humanoid then
		stopTurn(self)
		self._anchored = false
		if self._anchorPart then
			self._anchorPart.Parent = nil
		end
		humanoid.CameraOffset = Vector3.new(self._settings.shoulderOffset, 0, 0)
		if camera().CameraSubject ~= humanoid then
			camera().CameraSubject = humanoid
		end
	end
end

local function restore(self: CameraController)
	if self._bound then
		RunService:UnbindFromRenderStep(BINDING)
		self._bound = false
	end
	camera().CameraType = Enum.CameraType.Custom
	if self._anchored and self._anchorPart then
		camera().CameraSubject = self._anchorPart
	else
		self:subject(Players.LocalPlayer.Character)
	end
end

-- First solid thing between two points, ignoring host rigs.
local function obstruction(from: Vector3, to: Vector3, hosts: Instance?): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if hosts then { hosts } else {}
	params.RespectCanCollide = true
	return workspace:Raycast(from, to - from, params)
end

local function step(self: CameraController)
	local targetId = self._transition.targetId
	local model = if targetId then self._findModel(targetId) else nil
	local humanoid, root = partsOf(model)
	-- Wait for both the rig and the Character property to replicate.
	local ready = humanoid ~= nil and root ~= nil and Players.LocalPlayer.Character == model

	local destination: CFrame? = nil
	local blocked = false
	if ready and root and model then
		local look = self._from.LookVector
		local focus = root.Position + EYE_HEIGHT + self._from.RightVector * self._settings.shoulderOffset
		local position = focus - look * self._zoom
		local wall = obstruction(focus, position, model.Parent)
		if wall then
			position = wall.Position + wall.Normal * WALL_GAP
		end
		destination = CFrame.lookAt(position, focus)
		blocked = obstruction(self._from.Position, position, model.Parent) ~= nil
	end
	local result = self._transition:update(os.clock(), ready, blocked)
	local view = camera()
	if result.action == "hold" then
		view.CameraType = Enum.CameraType.Scriptable
		view.CFrame = self._from
	elseif (result.action == "blend" or result.action == "finish") and destination then
		view.CameraType = Enum.CameraType.Scriptable
		view.CFrame = self._from:Lerp(destination, result.alpha)
	end
	if result.action == "finish" then
		self._anchored = false
	end
	if result.action == "finish" or result.action == "abort" then
		restore(self)
	end
end

local function bind(self: CameraController)
	if not self._bound then
		self._bound = true
		RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 1, function()
			step(self)
		end)
	end
end

-- Orbits a fixed point. Without a position it keeps the current one, or takes the point
-- the camera is looking at.
function CameraController.anchor(self: CameraController, position: Vector3?)
	local part = self._anchorPart
	if not part then
		part = Instance.new("Part")
		part.Name = "LastHostCameraAnchor"
		part.Size = Vector3.one * 0.2
		part.Anchored = true
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		self._anchorPart = part
	end
	local anchorPart = part :: Part
	if position then
		anchorPart.Position = position + EYE_HEIGHT
	elseif not self._anchored then
		anchorPart.Position = camera().Focus.Position
	end
	anchorPart.Parent = camera()
	self._anchored = true
	self:cancel()
end

-- Turns the orbiting camera toward a point, so an off-screen candidate comes into view.
function CameraController.turnToward(self: CameraController, point: Vector3, instant: boolean)
	local anchorPart = self._anchorPart
	if not self._anchored or not anchorPart or self._transition.mode ~= "idle" then
		return
	end
	local focus = anchorPart.Position
	local offset = point - focus
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude < 1 then
		return -- directly above or below: no heading to turn to
	end
	-- Slightly downward, and never steep enough to lose the horizon.
	local pitch = math.clamp(offset.Unit.Y - 0.15, -0.5, 0.2)
	local goal = CFrame.lookAt(Vector3.zero, flat.Unit + Vector3.new(0, pitch, 0))
	local from = CFrame.lookAt(Vector3.zero, camera().CFrame.LookVector)
	local since, duration = os.clock(), if instant then 0 else self._settings.turnDuration
	stopTurn(self)
	self._turning = true
	RunService:BindToRenderStep(TURN_BINDING, Enum.RenderPriority.Camera.Value + 1, function()
		local progress = if duration <= 0 then 1 else math.min(1, (os.clock() - since) / duration)
		local view = camera()
		local look = from:Lerp(goal, progress * progress * (3 - 2 * progress)).LookVector
		local position = focus - look * (view.CFrame.Position - view.Focus.Position).Magnitude
		local wall = obstruction(focus, position, self._hosts())
		if wall then
			position = wall.Position + wall.Normal * WALL_GAP
		end
		view.CFrame = CFrame.lookAt(position, focus)
		if progress >= 1 then
			stopTurn(self)
		end
	end)
end

-- A request was sent: hold the view so it cannot snap before the server answers.
function CameraController.hold(self: CameraController)
	stopTurn(self)
	capture(self)
	self._transition:hold(os.clock())
	bind(self)
end

function CameraController.moveTo(self: CameraController, bodyId: string, instant: boolean)
	stopTurn(self)
	if self._transition.mode == "idle" then
		capture(self)
	end
	self._transition:blendTo(bodyId, os.clock(), instant)
	bind(self)
end

function CameraController.cancel(self: CameraController)
	self._transition:cancel()
	restore(self)
end

function CameraController.isIdle(self: CameraController): boolean
	return self._transition.mode == "idle"
end

return CameraController
