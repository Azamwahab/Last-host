--!strict
-- Shapes shared by the director and the behaviour modules.

local AIHandoff = require("../AIHandoff")
local HostRegistry = require("../HostRegistry")
local Navigator = require("./Navigator")
local Vec = require("./Vec")

export type Body = HostRegistry.Body

export type Agent = {
	body: Body,
	lease: AIHandoff.Lease,
	faction: string,
	home: Vec.Vec,
	state: string,
	dormant: boolean,
	nav: Navigator.Nav,
	speed: number,
	targetId: string?,
	nextThinkAt: number,
	-- Damage taken from each attacker, recently.
	hurtBy: { [string]: { amount: number, at: number } },
	unreachable: { [string]: number },
	lastSeen: { position: Vec.Vec, at: number }?,
	wanderAt: number,
	-- Armed humans
	reactAt: number,
	burstLeft: number,
	nextShotAt: number,
	-- Infected
	windupEndsAt: number?,
	recoverUntil: number?,
}

export type Sighting = { body: Body, position: Vec.Vec, distance: number }

export type Noise = { bodyId: string, position: Vec.Vec, at: number }

-- What behaviour modules may ask of the director.
export type Context = {
	settings: any,
	weapons: { [string]: any },
	now: number,
	random: () -> number,
	combat: any,
	position: (body: Body) -> Vec.Vec?,
	bodyById: (bodyId: string) -> Body?,
	classOf: (classId: string) -> any,
	perceive: (agent: Agent, faction: string, range: number) -> { Sighting },
	lineOfSight: (source: Body, target: Body) -> boolean,
	lineOfFire: (source: Body, target: Body) -> boolean,
	clearPath: (body: Body, goal: Vec.Vec) -> boolean,
	noiseFor: (agent: Agent, range: number) -> Noise?,
	enter: (agent: Agent, state: string) -> (),
	phase: (agent: Agent, phase: string?) -> (),
	go: (agent: Agent, goal: Vec.Vec, speed: number) -> (),
	halt: (agent: Agent) -> (),
	face: (agent: Agent, point: Vec.Vec) -> (),
}

return nil
