--!strict
-- Persistent possession controller: connects the pure client logic to Roblox.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local CameraController = require("./View/CameraController")
local CameraTransition = require("./Core/CameraTransition")
local ControllerHandle = require("./ControllerHandle")
local Highlights = require("./View/Highlights")
local Hud = require("./View/Hud")
local HudModel = require("./Core/HudModel")
local Input = require("./View/Input")
local Layout = require("./Core/Layout")
local Movement = require("./View/Movement")
local PossessionClient = require("./Core/PossessionClient")
local Targeting = require("./Core/Targeting")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))
local Protocol = require(shared:WaitForChild("PossessionProtocol"))

local TICK = 0.1

if ControllerHandle.controller then
	return
end

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild(Protocol.folderName)
local requestRemote = remotes:WaitForChild(Protocol.requestName) :: RemoteEvent
local queryRemote = remotes:WaitForChild(Protocol.queryName) :: RemoteEvent
local eventRemote = remotes:WaitForChild(Protocol.eventName) :: RemoteEvent

local function hostsFolder(): Instance?
	return workspace:FindFirstChild(Protocol.hostsFolderName)
end

local function findModel(bodyId: string): Model?
	local hosts = hostsFolder()
	for _, model in if hosts then hosts:GetChildren() else {} do
		if model:GetAttribute(Protocol.bodyIdAttribute) == bodyId and model:IsA("Model") then
			return model
		end
	end
	return nil
end

local presentation = Config.presentation
local cameraController =
	CameraController.new(CameraTransition.new(Config.control), presentation, findModel)
local highlights = Highlights.new()
local movement = Movement.new(presentation.animations)
local isTouch = false
local hud: Hud.Hud
local render: () -> ()

local controller: PossessionClient.PossessionClient
controller = PossessionClient.new({
	settings = Config.control,
	now = os.clock,
	sendRequest = function(payload)
		requestRemote:FireServer(payload)
	end,
	sendQuery = function(payload)
		queryRemote:FireServer(payload)
	end,
	notify = function(notification)
		if notification.kind == "transferStarted" then
			cameraController:hold()
		elseif notification.kind == "transferFailed" then
			cameraController:cancel()
		elseif notification.kind == "controlChanged" then
			local bodyId, previous = notification.bodyId, notification.previousBodyId
			if bodyId then
				local reduced = GuiService.ReducedMotionEnabled
				cameraController:moveTo(bodyId, previous == nil or reduced)
				if previous and not reduced then
					highlights:pulse(findModel(previous), findModel(bodyId))
				end
			else
				cameraController:cancel()
			end
		end
	end,
})
ControllerHandle.controller = controller

local function press()
	controller:press()
	render()
end
local function cycle()
	controller:cycle()
	render()
end
local function cancel()
	controller:cancel()
	render()
end

hud = Hud.new(player:WaitForChild("PlayerGui"), { press = press, cycle = cycle, cancel = cancel })

local function controlledModel(): Model?
	local body = controller.state.body
	local character = player.Character
	if body and character and character:GetAttribute(Protocol.bodyIdAttribute) == body.bodyId then
		return character
	end
	return nil
end

-- Only the server-approved targets are tested, and only while targeting is open.
local function updateCandidates()
	local targeting = controller.state.targeting
	local camera = workspace.CurrentCamera
	local hosts = hostsFolder()
	if not targeting.open or not camera or not hosts then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { hosts }
	local eye = camera.CFrame.Position

	local candidates: { Targeting.Candidate } = {}
	for bodyId in targeting.targets do
		local model = findModel(bodyId)
		local torso = model and model:FindFirstChild("UpperTorso")
		if model and torso and torso:IsA("BasePart") then
			local _, onScreen = camera:WorldToViewportPoint(torso.Position)
			local visible = false
			for _, part in { torso, model:FindFirstChild("Head") :: Instance? } do
				if onScreen and part and part:IsA("BasePart") then
					visible = visible or workspace:Raycast(eye, part.Position - eye, params) == nil
				end
			end
			local offset = torso.Position - eye
			table.insert(candidates, {
				id = bodyId,
				angle = math.acos(math.clamp(camera.CFrame.LookVector:Dot(offset.Unit), -1, 1)),
				distance = offset.Magnitude,
				visible = visible,
			})
		end
	end
	controller:setCandidates(Targeting.rank(candidates, targeting.selectedId))
end

function render()
	local state = controller.state
	local model = controlledModel()
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local view = HudModel.build(
		state,
		controller:cooldownRemaining(),
		if humanoid then humanoid.Health else nil,
		isTouch
	)
	local size = hud.gui.AbsoluteSize
	hud:render(view, Layout.compute(size.X, size.Y, isTouch), isTouch)

	local models: { Model } = {}
	for _, bodyId in state.targeting.order do
		local target = findModel(bodyId)
		if target then
			table.insert(models, target)
		end
	end
	local selected = state.targeting.selectedId
	highlights:show(models, if selected then findModel(selected) else nil)
end

eventRemote.OnClientEvent:Connect(function(event: any)
	controller:handle(event)
	render()
end)
Input.connect({
	press = press,
	cycle = cycle,
	cancel = cancel,
	deviceChanged = function(touch)
		isTouch = touch
		render()
	end,
})

player.CameraMaxZoomDistance = presentation.maxZoom
player.CameraMinZoomDistance = presentation.minZoom
local camera = workspace.CurrentCamera
if camera then
	camera.FieldOfView = presentation.fieldOfView
end
-- The HUD shows health. SetCoreGuiEnabled can fail this early.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(delta)
	elapsed += delta
	if elapsed < TICK then
		return
	end
	elapsed = 0
	local character = player.Character
	controller:update(
		if character then character:GetAttribute(Protocol.bodyIdAttribute) :: string? else nil
	)
	updateCandidates()
	local model = controlledModel()
	movement:update(model)
	if model and cameraController:isIdle() then
		cameraController:subject(model)
	end
	render()
end)

controller:start()
print(`[LastHost] client ready: {Config.candidateId}`)
