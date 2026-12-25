--!strict
--[[
	Network contract for possession. See TECHNICAL_ARCHITECTURE.md.

	Client -> server (RequestPossession): PossessionRequest
	Server -> client (PossessionEvent):   PossessionEvent

	Rules for clients:
	- Send a requestId greater than every earlier one. Repeated or lower IDs are rejected.
	- sessionId and sourceBodyId only prove the request is not stale. The server never
	  trusts them as identity.
	- Apply an event only if its revision is higher than the last one applied.
	- Switch camera and input only on ControlGranted or TransferCommitted, once
	  Player.Character carries the matching BodyId attribute. On TransferRejected keep the
	  body named in the event. On ControlLost stop all control;
	  a bodyId is present only for RollbackFailed, where the body stays reserved.
	- Rate-limited requests get no reply. Treat a missing reply as a failed request.
]]

export type PossessionRequest = {
	requestId: number,
	sessionId: string,
	sourceBodyId: string,
	targetBodyId: string,
}

export type PossessionEvent = {
	type: "ControlGranted" | "TransferCommitted" | "TransferRejected" | "ControlLost",
	sessionId: string,
	revision: number,
	bodyId: string?, -- body controlled after this event
	cooldownRemaining: number,
	requestId: number?,
	transferId: string?,
	previousBodyId: string?,
	code: string?, -- rejection code, or the reason control was lost
}

local PossessionProtocol = {
	folderName = "LastHostRemotes",
	requestName = "RequestPossession",
	eventName = "PossessionEvent",
	bodyIdAttribute = "BodyId",
	rejectionCodes = {
		"SessionClosed",
		"RateLimited",
		"InvalidRequest",
		"StaleRequest",
		"SessionMismatch",
		"NotEmbodied",
		"SourceMismatch",
		"SourceUnavailable",
		"TransferInProgress",
		"OnCooldown",
		"TargetNotFound",
		"TargetIsSource",
		"TargetOccupied",
		"TargetUnavailable",
		"ClassNotPermitted",
		"OutOfRange",
		"Obstructed",
		"UnknownTransfer",
		"TransferExpired",
		"TargetChanged",
		"TransferFailed",
	},
}

return PossessionProtocol
