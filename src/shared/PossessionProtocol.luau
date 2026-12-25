--!strict
--[[
	Network contract for possession. See TECHNICAL_ARCHITECTURE.md.

	Client -> server (RequestPossession): PossessionRequest
	Client -> server (QueryPossession):   PossessionQuery
	Server -> client (PossessionEvent):   PossessionEvent

	Rules for clients:
	- Send a requestId greater than every earlier one. Repeated or lower IDs are rejected.
	  A Snapshot reports lastRequestId so a client can continue the sequence.
	- sessionId and sourceBodyId only prove the request is not stale. The server never
	  trusts them as identity.
	- ControlGranted, TransferCommitted, TransferRejected and ControlLost raise the
	  revision; apply one only if its revision is higher than the last applied.
	  Snapshot and Targets carry the current revision without raising it.
	- Switch camera and input only when an event names a new bodyId, once the matching rig
	  has replicated. On ControlLost stop all control.
	- Targets lists hosts the server would accept now. It is advice only; the request is
	  validated again.
	- Rate-limited requests and queries get no reply. Treat a missing reply as a failure.
]]

export type PossessionRequest = {
	requestId: number,
	sessionId: string,
	sourceBodyId: string,
	targetBodyId: string,
}

export type PossessionQuery = {
	kind: "Sync" | "Targets",
	queryId: number,
}

export type PossessionEvent = {
	type: "ControlGranted"
		| "TransferCommitted"
		| "TransferRejected"
		| "ControlLost"
		| "Snapshot"
		| "Targets",
	sessionId: string,
	revision: number,
	bodyId: string?, -- body controlled after this event
	cooldownRemaining: number,
	requestId: number?,
	transferId: string?,
	previousBodyId: string?,
	code: string?, -- rejection code, or the reason control was lost
	phase: string, -- "Disembodied", "Active" or "Faulted"
	body: { [string]: any }?, -- summary of the controlled body
	queryId: number?,
	lastRequestId: number?, -- Snapshot only
	targets: { { [string]: any } }?, -- Targets only
}

local PossessionProtocol = {
	folderName = "LastHostRemotes",
	requestName = "RequestPossession",
	eventName = "PossessionEvent",
	queryName = "QueryPossession",
	hostsFolderName = "Hosts",
	bodyIdAttribute = "BodyId",
	aiAttribute = "AIControlled", -- true while the server drives the rig
	phaseAttribute = "AIPhase", -- "windup" or "recover" during an infected attack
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
