--!strict
--[[
	Studio-only keyboard shortcuts for the test bench. New requests go through the client's
	own controller, so there is one request sequence. Replay and burst resend an already
	used request, which the server must refuse. Keys avoid the game's own bindings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

if not RunService:IsStudio() then
	return
end

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Protocol = require(shared:WaitForChild("PossessionProtocol"))
local remotes = ReplicatedStorage:WaitForChild(Protocol.folderName)
local requestRemote = remotes:WaitForChild(Protocol.requestName) :: RemoteEvent
local eventRemote = remotes:WaitForChild(Protocol.eventName) :: RemoteEvent

local client = script.Parent.Parent:WaitForChild("LastHostClient")
local ControllerHandle = (require :: any)(client:WaitForChild("ControllerHandle"))

local SLOT_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}
local COMMAND_KEYS = {
	[Enum.KeyCode.N] = "ResetTargets",
	[Enum.KeyCode.H] = "InfectedAttacksPlayer",
	[Enum.KeyCode.J] = "InfectedAttacksAI",
	[Enum.KeyCode.K] = "AIShoots",
	[Enum.KeyCode.M] = "Encounter",
	[Enum.KeyCode.Z] = "Fixtures",
	[Enum.KeyCode.T] = "ToggleAI",
	[Enum.KeyCode.G] = "Barricade",
	[Enum.KeyCode.L] = "KillNearestAI",
	[Enum.KeyCode.Y] = "EmptyMagazine",
	[Enum.KeyCode.U] = "DrainAmmo",
	[Enum.KeyCode.F] = "AIStatus",
	[Enum.KeyCode.Six] = "KillPlayer",
	[Enum.KeyCode.Seven] = "KillPlayerOnCooldown",
	[Enum.KeyCode.Eight] = "KillPlayerAlone",
	[Enum.KeyCode.Nine] = "KillPlayerUnreachable",
	[Enum.KeyCode.Minus] = "KillPlayerThenHost",
	[Enum.KeyCode.Equals] = "DuplicateDeaths",
	[Enum.KeyCode.LeftBracket] = "FailNextAttach",
	[Enum.KeyCode.Semicolon] = "RestartCycles",
	[Enum.KeyCode.BackSlash] = "MissionLastSeconds",
	[Enum.KeyCode.E] = "MissionClearAll",
	[Enum.KeyCode.Period] = "StressPreset",
	[Enum.KeyCode.Comma] = "StressMode",
	[Enum.KeyCode.Quote] = "StressStart",
}
local BURST_SIZE = 10

local startingBodyId: string? = nil
local startingSession: string? = nil
local lastEmergency: { [string]: any }? = nil

eventRemote.OnClientEvent:Connect(function(event: any)
	if event.type == "Targets" or event.type == "Snapshot" then
		return
	end
	if event.sessionId ~= startingSession then
		startingSession, startingBodyId = event.sessionId, nil
	end
	startingBodyId = startingBodyId or event.bodyId
	lastEmergency = event.emergency or lastEmergency
	print(`[DevTest client] {event.type} {event.code or ""} body={event.bodyId or "none"}`)
end)

local function bodyIdForSlot(slot: number): string?
	local hosts = workspace:FindFirstChild(Protocol.hostsFolderName)
	for _, model in if hosts then hosts:GetChildren() else {} do
		if model:GetAttribute("TestSlot") == slot then
			return model:GetAttribute(Protocol.bodyIdAttribute) :: string?
		end
	end
	return nil
end

local function request(targetId: string?)
	local controller = ControllerHandle.controller
	if not controller or not targetId then
		print("[DevTest client] no target or controller")
		return
	end
	if not controller:requestTarget(targetId) then
		print("[DevTest client] not sent: transfer pending, cooling down or no body")
	end
end

-- A well-formed emergency request sent whether or not one is running, which the server
-- must refuse once the window has closed.
local function lateRequest()
	local controller = ControllerHandle.controller
	local target = bodyIdForSlot(1)
	local emergency = lastEmergency
	if not controller or not emergency or not target then
		print("[DevTest client] no earlier emergency or no target")
		return
	end
	local requestId = controller._nextRequestId
	controller._nextRequestId += 1
	requestRemote:FireServer({
		requestId = requestId,
		sessionId = controller.state.sessionId,
		sourceBodyId = emergency.bodyId,
		targetBodyId = target,
		emergencyId = emergency.id,
	})
end

local function resend(times: number)
	local controller = ControllerHandle.controller
	local payload = controller and controller.state.lastRequest
	if not payload then
		print("[DevTest client] nothing to resend")
		return
	end
	for _ = 1, times do
		requestRemote:FireServer(payload)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local slot = SLOT_KEYS[input.KeyCode]
	if slot then
		request(bodyIdForSlot(slot))
	elseif input.KeyCode == Enum.KeyCode.Zero then
		request(startingBodyId)
	elseif COMMAND_KEYS[input.KeyCode] then
		local remote = ReplicatedStorage:WaitForChild("LastHostDevTest") :: RemoteEvent
		remote:FireServer(COMMAND_KEYS[input.KeyCode])
	elseif input.KeyCode == Enum.KeyCode.RightBracket then
		lateRequest()
	elseif input.KeyCode == Enum.KeyCode.P then
		resend(1)
	elseif input.KeyCode == Enum.KeyCode.B then
		resend(BURST_SIZE)
	end
end)
