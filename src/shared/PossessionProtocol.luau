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
	- ControlGranted, TransferCommitted, TransferRejected, ControlLost, EmergencyStarted,
	  RunFailed and RunCompleted raise the revision; apply one only if its revision is
	  higher than the last applied. Snapshot, Targets, Mission and RestartRejected carry
	  the current revision without raising it.
	- Switch camera and input only when an event names a new bodyId, once the matching rig
	  has replicated. On ControlLost stop all control.
	- Targets lists hosts the server would accept now. It is advice only; the request is
	  validated again.
	- Rate-limited requests and queries get no reply. Treat a missing reply as a failure.
	- After EmergencyStarted, a request must carry that emergency's id, and sourceBodyId is
	  the dead host. The remaining time is for display; the server decides what is in time.
	- Send a Ready query once the host's rig is visible and controlled, until the mission
	  runs. The infected and the clock wait for it. It grants nothing.
	- Every event carries the mission. Count down locally from it; only the server decides
	  when it is over.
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
	sessionId: string, -- the finished run, so a repeated request cannot reset the next one
}

export type Emergency = {
	id: string,
	bodyId: string, -- the dead host
	remaining: number, -- seconds
	anchor: { x: number, y: number, z: number }, -- where the host died, for the camera
}

-- How a run ended. Figures are the server's and never change afterwards.
export type Result = {
	cause: string,
	survivedSeconds: number,
	possessions: number, -- without rescues
	rescues: number,
	infectedDefeated: number,
	survivors: number, -- living humans at the end
}

export type Mission = {
	state: string, -- "Waiting", "Running", "Completed" or "Failed"
	duration: number,
	remaining: number, -- seconds
	infectedLeft: number,
}

export type PossessionQuery = {
	kind: "Sync" | "Targets" | "Ready",
	queryId: number,
	sessionId: string?, -- Ready only
}

export type PossessionEvent = {
	type: "ControlGranted"
		| "TransferCommitted"
		| "TransferRejected"
		| "ControlLost"
		| "EmergencyStarted"
		| "RunFailed"
		| "RunCompleted"
		| "Mission"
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
	phase: string, -- "Disembodied", "Active", "Faulted", "Emergency", "Failed" or "Completed"
	emergency: Emergency?, -- while phase is "Emergency"
	result: Result?, -- while phase is "Failed" or "Completed"
	mission: Mission?,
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
		"RunOver",
		"PositionUnverified", -- the host moved farther than it could have walked
	},
	restartCodes = {
		"InvalidRequest",
		"SessionMismatch",
		"RestartInProgress",
		"NotFinished",
		"NotOwner",
		"OthersActive",
		"RestartFailed",
	},
	completionCauses = {
		"Survived", -- the time ran out with a living host
		"AllDefeated", -- every infected of the run is dead
	},
	failureCauses = {
		"EmergencyExpired", -- nobody was possessed in time
		"HostRemoved", -- the host left the world without dying; no rescue
		"LinkLost", -- the engine refused control and recovery ran out
		"StartFailed", -- the run could not be set up
	},
}

return PossessionProtocol
