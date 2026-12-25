--!strict
--[[
	Network contract for possession. See TECHNICAL_ARCHITECTURE.md.

	Client -> server (RequestPossession): PossessionRequest
	Client -> server (QueryPossession):   PossessionQuery
	Client -> server (RequestRestart):    RestartRequest
	Server -> client (PossessionEvent):   PossessionEvent

	Rules for clients:
	- Send a requestId greater than every earlier one. Repeated or lower IDs are rejected.
	  A Snapshot reports lastRequestId so a client can continue the sequence.
	- sessionId and sourceBodyId only prove the request is not stale. The server never
	  trusts them as identity.
	- ControlGranted, TransferCommitted, TransferRejected, ControlLost, EmergencyStarted
	  and RunFailed raise the revision; apply one only if its revision is higher than the
	  last applied. Snapshot, Targets and RestartRejected carry the current revision
	  without raising it.
	- Switch camera and input only when an event names a new bodyId, once the matching rig
	  has replicated. On ControlLost stop all control.
	- Targets lists hosts the server would accept now. It is advice only; the request is
	  validated again.
	- Rate-limited requests and queries get no reply. Treat a missing reply as a failure.
	- After EmergencyStarted, a request must carry that emergency's id, and sourceBodyId is
	  the dead host. The remaining time is for display; the server decides what is in time.
	- A restart replaces the session. A Snapshot with the new sessionId is the only event
	  that may move a client to it; nothing from the old session applies afterwards.
]]

export type PossessionRequest = {
	requestId: number,
	sessionId: string,
	sourceBodyId: string,
	targetBodyId: string,
	emergencyId: string?, -- required during an emergency, forbidden otherwise
}

export type RestartRequest = {
	sessionId: string, -- the failed run, so a repeated request cannot reset the next one
}

export type Emergency = {
	id: string,
	bodyId: string, -- the dead host
	remaining: number, -- seconds
	anchor: { x: number, y: number, z: number }, -- where the host died, for the camera
}

export type Failure = {
	cause: string,
	survivedSeconds: number,
	possessions: number,
	infectedDefeated: number,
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
		| "EmergencyStarted"
		| "RunFailed"
		| "RestartRejected"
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
	phase: string, -- "Disembodied", "Active", "Faulted", "Emergency" or "Failed"
	emergency: Emergency?, -- while phase is "Emergency"
	failure: Failure?, -- while phase is "Failed"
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
	restartName = "RequestRestart",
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
		"EmergencyActive", -- an ordinary request during an emergency
		"NoEmergency",
		"EmergencyExpired",
		"RunFailed",
	},
	restartCodes = {
		"InvalidRequest",
		"SessionMismatch",
		"RestartInProgress",
		"NotFailed",
		"NotOwner",
		"OthersActive",
		"RestartFailed",
	},
	failureCauses = {
		"EmergencyExpired", -- nobody was possessed in time
		"HostRemoved", -- the host left the world without dying; no rescue
		"LinkLost", -- the engine refused control and recovery ran out
		"StartFailed", -- the run could not be set up
	},
}

return PossessionProtocol
