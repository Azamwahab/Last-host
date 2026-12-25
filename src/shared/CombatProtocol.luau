--!strict
--[[
	Network contract for combat. See TECHNICAL_ARCHITECTURE.md.

	Client -> server (RequestCombat): CombatRequest. It never carries damage or hits.
	Server -> client (CombatEvent):   CombatEvent

	Rules for clients:
	- requestId must increase. A StaleRequest rejection reports lastRequestId.
	- bodyId and generation name the body and control period the input was meant for.
	- Apply a state only for the current bodyId and generation, and only if its version is
	  not older than the last applied.
	- Rate-limited requests get no reply.

	NpcShot is sent to every player for presentation only and carries no combat state.
]]

export type Vec = { x: number, y: number, z: number }

export type CombatRequest = {
	requestId: number,
	sessionId: string,
	bodyId: string,
	generation: number,
	action: "Fire" | "Reload" | "Equip",
	weapon: string,
	aim: Vec?, -- Fire only: the world point under the crosshair
}

export type BodyCombatState = {
	bodyId: string,
	generation: number,
	version: number,
	health: number,
	maxHealth: number,
	equipment: { string },
	equipped: string?,
	ammo: { [string]: number },
	reserve: { [string]: number },
	reloadRemaining: number?,
}

export type CombatEvent = {
	type: "Fired" | "State" | "Rejected" | "NpcShot",
	sessionId: string,
	bodyId: string?, -- NpcShot: the shooter
	requestId: number?,
	code: string?,
	lastRequestId: number?,
	state: BodyCombatState?,
	shots: { { from: Vec, to: Vec, hit: boolean } }?, -- Fired and NpcShot
	hits: { { bodyId: string, damage: number, killed: boolean } }?, -- Fired only
}

local CombatProtocol = {
	requestName = "RequestCombat",
	eventName = "CombatEvent",
	rejectionCodes = {
		"SessionClosed",
		"RateLimited",
		"InvalidRequest",
		"StaleRequest",
		"SessionMismatch",
		"NotEmbodied",
		"Transferring",
		"SourceMismatch",
		"StaleController",
		"Dead",
		"NoWeapon",
		"WrongWeapon",
		"Reloading",
		"TooFast",
		"Empty",
		"MagazineFull",
		"NoReserve",
		"AlreadyEquipped",
		"Unavailable",
		"InvalidAim",
		"InvalidTarget",
		"OutOfRange",
		"Obstructed",
	},
}

return CombatProtocol
