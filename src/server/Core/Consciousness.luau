--!strict
-- A player's identity within one session. It never stores body state; which body it
-- controls is answered by HostRegistry.bodyOf.

export type Phase =
	"Disembodied" -- controls no body
	| "Active"
	| "Committing" -- inside the non-yielding commit step
	| "Faulted" -- recovery failed; controls nothing until a bounded retry succeeds
	| "Emergency" -- the controlled body died; another may be possessed until the deadline
	-- The run is over for this consciousness; only a new session follows.
	| "Failed"
	| "Completed"

export type Vec = { x: number, y: number, z: number }

-- Where the server saw a host die. Plain values, so it outlives the rig.
export type Anchor = { root: Vec, eye: Vec }

export type Emergency = {
	id: string,
	bodyId: string, -- the dead body
	endsAt: number, -- set once, never moved
	anchor: Anchor,
}

export type Result = {
	cause: string,
	survivedSeconds: number,
	possessions: number,
	rescues: number,
	infectedDefeated: number,
	survivors: number, -- living humans, the player's own host included
}

export type Consciousness = {
	id: string,
	sessionId: string,
	userId: number,
	phase: Phase,
	-- Session resources start empty every run. Values are earned in P5.
	resources: { synchronization: number, energy: number },
	-- Permanent progression is loaded in P6.
	progression: { [string]: any },
	cooldownEndsAt: number,
	lastRequestId: number,
	requestTokens: number,
	tokensUpdatedAt: number,
	queryTokens: number,
	queryTokensUpdatedAt: number,
	revision: number,
	pendingTransferId: string?,
	ready: boolean, -- its client has reported that it sees and controls its host
	-- Set while Faulted: the body to try to restore, and attempts made.
	recovery: { bodyId: string, attempts: number }?,
	emergency: Emergency?,
	result: Result?,
}

local Consciousness = {}

function Consciousness.new(
	id: string,
	sessionId: string,
	userId: number,
	requestTokens: number,
	now: number,
	queryTokens: number
): Consciousness
	return {
		id = id,
		sessionId = sessionId,
		userId = userId,
		phase = "Disembodied",
		resources = { synchronization = 0, energy = 0 },
		progression = {},
		cooldownEndsAt = 0,
		lastRequestId = 0,
		requestTokens = requestTokens,
		tokensUpdatedAt = now,
		queryTokens = queryTokens,
		queryTokensUpdatedAt = now,
		revision = 0,
		pendingTransferId = nil,
		ready = false,
		recovery = nil,
		emergency = nil,
		result = nil,
	}
end

return Consciousness
