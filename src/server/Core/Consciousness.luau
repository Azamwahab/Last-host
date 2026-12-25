--!strict
-- A player's identity within one session. It never stores body state; which body it
-- controls is answered by HostRegistry.bodyOf.

export type Phase =
	"Disembodied" -- controls no body
	| "Active"
	| "Committing" -- inside the non-yielding commit step
	| "Faulted" -- engine state could not be reconciled; transfers are frozen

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
	revision: number,
	pendingTransferId: string?,
}

local Consciousness = {}

function Consciousness.new(
	id: string,
	sessionId: string,
	userId: number,
	requestTokens: number,
	now: number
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
		revision = 0,
		pendingTransferId = nil,
	}
end

return Consciousness
