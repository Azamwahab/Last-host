--!strict
-- Studio-only keyboard client for the test bench. It sends ordinary possession requests.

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

local SLOT_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}
local BURST_SIZE = 10

local sessionId: string? = nil
local bodyId: string? = nil
local startingBodyId: string? = nil
local revision = 0
local requestId = 0
local lastRequest: { [string]: any }? = nil

eventRemote.OnClientEvent:Connect(function(event: any)
	if event.revision <= revision then
		return
	end
	revision = event.revision
	sessionId = event.sessionId
	bodyId = event.bodyId
	startingBodyId = startingBodyId or event.bodyId
	print(`[DevTest client] {event.type} {event.code or ""} body={event.bodyId or "none"}`)
end)

local function bodyIdForSlot(slot: number): string?
	local hosts = workspace:FindFirstChild("Hosts")
	for _, model in if hosts then hosts:GetChildren() else {} do
		if model:GetAttribute("TestSlot") == slot then
			return model:GetAttribute(Protocol.bodyIdAttribute) :: string?
		end
	end
	return nil
end

local function request(targetId: string?)
	if not targetId or not sessionId or not bodyId then
		print("[DevTest client] no target or no controlled body")
		return
	end
	requestId += 1
	lastRequest = {
		requestId = requestId,
		sessionId = sessionId,
		sourceBodyId = bodyId,
		targetBodyId = targetId,
	}
	requestRemote:FireServer(lastRequest)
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
	elseif input.KeyCode == Enum.KeyCode.R and lastRequest then
		requestRemote:FireServer(lastRequest)
	elseif input.KeyCode == Enum.KeyCode.B then
		for _ = 1, BURST_SIZE do
			request(bodyIdForSlot(1))
		end
	end
end)
