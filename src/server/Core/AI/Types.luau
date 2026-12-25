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
	full: boolean, -- false: an infected simulated at the reduced rate
	nextMoveAt: number,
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
	nextReachAt: number, -- when to test again whether a blocked target can be hit
	windupEndsAt: number?,
	recoverUntil: number?,
	circleUntil: number, -- moving to another side of a target that has no free place
	circleSide: number, -- 1 or -1
}

export type Sighting = { body: Body, position: Vec.Vec, distance: number }

-- Where bodies may go: the edges, and known open spots on any floor.
export type Space = {
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number },
	points: { Vec.Vec },
}

export type Noise = { bodyId: string, position: Vec.Vec, at: number }

-- What behaviour modules may ask of the director.
export type Context = {
	settings: any,
	space: Space,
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
	reach: (source: Body, target: Body) -> boolean, -- nothing solid in between, glass included
	-- Whether another infected may start hitting this target now.
	mayAttack: (targetId: string) -> boolean,
	hasFreePlace: (targetId: string) -> boolean, -- the same, without taking the place
	clearPath: (body: Body, goal: Vec.Vec) -> boolean,
	noiseFor: (agent: Agent, range: number) -> Noise?,
	enter: (agent: Agent, state: string) -> (),
	phase: (agent: Agent, phase: string?) -> (),
	go: (agent: Agent, goal: Vec.Vec, speed: number) -> (),
	halt: (agent: Agent) -> (),
	face: (agent: Agent, point: Vec.Vec) -> (),
}

return nil
