--!strict
-- Persistent client controller: connects the pure possession and combat logic to Roblox.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local CameraController = require("./View/CameraController")
local CameraTransition = require("./Core/CameraTransition")
local CombatClient = require("./Core/CombatClient")
local CombatEffects = require("./View/CombatEffects")
local ControllerHandle = require("./ControllerHandle")
local Highlights = require("./View/Highlights")
local Hud = require("./View/Hud")
local HudModel = require("./Core/HudModel")
local Input = require("./View/Input")
local Layout = require("./Core/Layout")
local Movement = require("./View/Movement")
local NpcView = require("./View/NpcView")
local PossessionClient = require("./Core/PossessionClient")
local SceneDetail = require("./View/SceneDetail")
local Targeting = require("./Core/Targeting")
local VisualQuality = require("./Core/VisualQuality")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local CombatProtocol = require(shared:WaitForChild("CombatProtocol"))
local Config = require(shared:WaitForChild("Config"))
local Protocol = require(shared:WaitForChild("PossessionProtocol"))

local TICK = 0.1
local AIM_RANGE = 1000
local FACE_SECONDS = 0.6 -- the host keeps facing the aim this long after a shot

if ControllerHandle.controller then
	return
end

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild(Protocol.folderName)
local requestRemote = remotes:WaitForChild(Protocol.requestName) :: RemoteEvent
local queryRemote = remotes:WaitForChild(Protocol.queryName) :: RemoteEvent
local eventRemote = remotes:WaitForChild(Protocol.eventName) :: RemoteEvent
local combatRequest = remotes:WaitForChild(CombatProtocol.requestName) :: RemoteEvent
local restartRemote = remotes:WaitForChild(Protocol.restartName) :: RemoteEvent
local combatEvent = remotes:WaitForChild(CombatProtocol.eventName) :: RemoteEvent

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
	CameraController.new(CameraTransition.new(Config.control), presentation, findModel, hostsFolder)
local highlights = Highlights.new()
local movement = Movement.new(presentation.animations)
local npcView = NpcView.new(presentation.animations, Config.npcPresentation, {
	controlled = Protocol.aiAttribute,
	phase = Protocol.phaseAttribute,
})
-- A phone or tablet starts with less decoration; anything else drops to it if it struggles.
local quality = VisualQuality.new(
	Config.visualQuality,
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Low" else "High"
)
local sceneDetail = SceneDetail.new(Config.urban.name)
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
	sendRestart = function(payload)
		restartRemote:FireServer(payload)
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
				cameraController:anchor(nil)
			end
		elseif notification.kind == "disembodied" then
			local at = notification.anchor
			cameraController:anchor(if at then Vector3.new(at.x, at.y, at.z) else nil)
		end
	end,
})
ControllerHandle.controller = controller

local function controlledModel(): Model?
	local body = controller.state.body
	local character = player.Character
	if body and character and character:GetAttribute(Protocol.bodyIdAttribute) == body.bodyId then
		return character
	end
	return nil
end

local combat: CombatClient.CombatClient
local effects = CombatEffects.new(function()
	return cameraController:isIdle()
end)
local faceUntil = 0

combat = CombatClient.new({
	settings = Config.combat,
	weapons = Config.weapons :: any,
	now = os.clock,
	send = function(payload)
		combatRequest:FireServer(payload)
	end,
	notify = function(notification)
		if notification.kind == "shot" then
			local weapon = Config.weapons[notification.weapon]
			faceUntil = os.clock() + FACE_SECONDS
			effects:shot(controlledModel(), weapon.recoil, GuiService.ReducedMotionEnabled)
		elseif notification.kind == "result" then
			effects:result(controlledModel(), notification.shots)
		elseif notification.kind == "resync" then
			controller:requestSync()
		end
	end,
})

-- Combat follows confirmed control, and yields all input to possession while it is busy.
local function syncCombat()
	local state = controller.state
	combat:sync(state.sessionId, state.body)
	combat:setSuppressed(
		state.phase ~= "Active" or state.pending ~= nil or state.targeting.open or controlledModel() == nil
	)
end

-- The pointer on desktop (the centre when Roblox locks it), the screen centre on touch.
local function screenAim(): Vector2
	local camera = workspace.CurrentCamera
	if isTouch and camera then
		return camera.ViewportSize / 2
	end
	return UserInputService:GetMouseLocation()
end

local function aimRay(): Ray?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local point = screenAim()
	return camera:ViewportPointToRay(point.X, point.Y)
end

-- World point under the crosshair. The server decides what a shot toward it hits.
local function aimPoint(): CombatClient.Vec?
	local ray = aimRay()
	if not ray then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = ray.Origin
	if root and root:IsA("BasePart") then
		-- Start level with the host, so scenery behind it cannot become the target.
		origin += ray.Direction * math.max(0, (root.Position - origin):Dot(ray.Direction))
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	local result = workspace:Raycast(origin, ray.Direction * AIM_RANGE, params)
	local hit = if result then result.Position else origin + ray.Direction * AIM_RANGE
	return { x = hit.X, y = hit.Y, z = hit.Z }
end

local turned: Humanoid? = nil
-- Turns the controlled host toward the aim while it is shooting.
local function faceAim(model: Model?)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local facing = humanoid ~= nil
		and humanoid.Health > 0
		and (combat.state.trigger or os.clock() < faceUntil)
	if turned and (turned ~= humanoid or not facing) then
		turned.AutoRotate = true
		turned = nil
	end
	local ray = aimRay()
	if facing and humanoid and root and root:IsA("BasePart") and ray then
		local flat = Vector3.new(ray.Direction.X, 0, ray.Direction.Z)
		if flat.Magnitude > 0.1 then
			humanoid.AutoRotate = false
			turned = humanoid
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
	end
end

local function press()
	controller:press()
	syncCombat()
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

local function fireDown()
	syncCombat()
	combat:triggerDown()
end
local function fireUp()
	combat:triggerUp()
end
local function reload()
	syncCombat()
	combat:reload()
	render()
end
local function restart()
	controller:restart()
	render()
end
local function switch()
	syncCombat()
	combat:switchWeapon()
	render()
end

hud = Hud.new(player:WaitForChild("PlayerGui"), {
	press = press,
	cycle = cycle,
	cancel = cancel,
	fireDown = fireDown,
	fireUp = fireUp,
	reload = reload,
	switch = switch,
	restart = restart,
})

local turnedTo: string? = nil
-- Only the server-approved targets are tested, and only while targeting is open.
local function updateCandidates()
	local targeting = controller.state.targeting
	local camera = workspace.CurrentCamera
	local hosts = hostsFolder()
	if not targeting.open or not camera or not hosts then
		turnedTo = nil
		return
	end
	local emergency = controller.state.phase == "Emergency"
	local offScreen: { [string]: Vector3 } = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { hosts }
	local eye = camera.CFrame.Position
	local ray = aimRay()
	local aimed = if ray then ray.Direction else camera.CFrame.LookVector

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
			if not onScreen then
				offScreen[bodyId] = torso.Position
			end
			local offset = torso.Position - eye
			table.insert(candidates, {
				id = bodyId,
				angle = math.acos(math.clamp(aimed:Dot(offset.Unit), -1, 1)),
				distance = offset.Magnitude,
				visible = visible,
			})
		end
	end
	controller:setCandidates(Targeting.rank(candidates, targeting.selectedId, emergency))
	-- There is no time to search for a host behind the camera, so look at it once.
	local selected = targeting.selectedId
	if emergency and selected and selected ~= turnedTo and offScreen[selected] then
		turnedTo = selected
		cameraController:turnToward(offScreen[selected], GuiService.ReducedMotionEnabled)
	end
end

function render()
	local state = controller.state
	local view = HudModel.build(
		state,
		controller:cooldownRemaining(),
		combat:display(),
		isTouch,
		controller:emergencyRemaining(),
		controller:missionRemaining()
	)
	local size = hud.gui.AbsoluteSize
	local emergency = view.emergency ~= nil
	hud:render(view, Layout.compute(size.X, size.Y, isTouch, emergency), isTouch)

	local models: { Model } = {}
	for _, bodyId in state.targeting.order do
		local target = findModel(bodyId)
		if target then
			table.insert(models, target)
		end
	end
	local selected = state.targeting.selectedId
	highlights:show(models, if selected then findModel(selected) else nil, emergency)
end

eventRemote.OnClientEvent:Connect(function(event: any)
	controller:handle(event)
	syncCombat()
	updateCandidates()
	render()
end)
combatEvent.OnClientEvent:Connect(function(event: any)
	if event.type == "NpcShot" then
		effects:npcShot(
			findModel(event.bodyId),
			event.shots,
			GuiService.ReducedMotionEnabled,
			Config.npcPresentation.maxDistance
		)
		return
	end
	combat:handle(event)
	render()
end)
Input.connect({
	press = press,
	cycle = cycle,
	cancel = cancel,
	fireDown = fireDown,
	fireUp = fireUp,
	reload = reload,
	switch = switch,
	restart = restart,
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
local iconHidden = false
RunService.Heartbeat:Connect(function(delta)
	quality:frame(delta)
	syncCombat()
	combat:update(aimPoint)
	faceAim(controlledModel())

	local display = combat:display()
	local targeting = controller.state.targeting.open
	local aiming = (targeting and controller.state.phase == "Emergency")
		or (controlledModel() ~= nil and (targeting or (display ~= nil and display.weapon ~= nil)))
	hud:setAim(if aiming then screenAim() else nil)
	-- On desktop the crosshair is the pointer. Restore the icon when there is no crosshair.
	local hide = aiming and not isTouch
	if hide ~= iconHidden then
		iconHidden = hide
		UserInputService.MouseIconEnabled = not hide
	end

	elapsed += delta
	if elapsed < TICK then
		return
	end
	elapsed = 0
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- A character counts once its rig is in the world with a root to control.
	local present = character ~= nil
		and character:IsDescendantOf(workspace)
		and character:FindFirstChild("HumanoidRootPart") ~= nil
	controller:update(
		if character and present then character:GetAttribute(Protocol.bodyIdAttribute) :: string? else nil,
		controlledModel() ~= nil and humanoid ~= nil and humanoid.Health <= 0,
		not game:IsLoaded()
	)
	updateCandidates()
	-- NPC animation first: it releases the body this player just took.
	local tier = if quality.tier == "High" then Config.visualQuality.High else Config.visualQuality.Low
	npcView:update(hostsFolder(), player.Character, GuiService.ReducedMotionEnabled, tier.animated)
	sceneDetail:update(os.clock(), quality.tier, tier, hostsFolder())
	local model = controlledModel()
	movement:update(model)
	if model and cameraController:isIdle() then
		cameraController:subject(model)
	end
	render()
end)

controller:start()
print(`[LastHost] client ready: {Config.candidateId}`)
