--!strict
--[[
	Runs every AI body from one place. Pure logic: the world is reached through the
	injected Engine, and nothing here yields.

	An agent exists only while its body holds a current AIHandoff lease. Thinking is
	staggered and capped per update, path computations are capped, and dead bodies are
	removed after a delay.

	Only settings.maxFull infected think at the full rate: the ones nearest to a player or
	in a fight. The rest decide, move and plan routes less often, but attack, take damage
	and die by exactly the same rules.
]]

local AIHandoff = require("../AIHandoff")
local HostRegistry = require("../HostRegistry")
local HumanBrain = require("./HumanBrain")
local Navigator = require("./Navigator")
local Tiers = require("./Tiers")
local Types = require("./Types")
local Vec = require("./Vec")
local WalkerBrain = require("./WalkerBrain")

type Body = HostRegistry.Body
type Agent = Types.Agent

export type Engine = {
	position: (body: Body) -> Vec.Vec?,
	moveTo: (body: Body, point: Vec.Vec, speed: number) -> (),
	stop: (body: Body) -> (),
	jump: (body: Body) -> (),
	face: (body: Body, point: Vec.Vec) -> (),
	-- Marks the rig as AI-driven; false also restores it for a player.
	setControlled: (body: Body, controlled: boolean) -> (),
	setPhase: (body: Body, phase: string?) -> (),
	lineOfSight: (source: Body, target: Body) -> boolean,
	lineOfFire: (source: Body, target: Body) -> boolean,
	reach: (source: Body, target: Body) -> boolean,
	clearPath: (body: Body, goal: Vec.Vec) -> boolean,
	-- Must call done exactly once, possibly later, with nil if there is no route.
	computePath: (body: Body, goal: Vec.Vec, done: ({ Navigator.Waypoint }?) -> ()) -> (),
}

export type Dependencies = {
	registry: HostRegistry.HostRegistry,
	handoff: AIHandoff.AIHandoff,
	combat: any,
	engine: Engine,
	settings: any,
	space: Types.Space,
	weapons: { [string]: any },
	classOf: (classId: string) -> any,
	now: () -> number,
	random: () -> number,
	observers: () -> { Vec.Vec }, -- where the players are, for dormancy
	keepCorpse: (body: Body) -> boolean,
	removeBody: (bodyId: string) -> (),
	log: (string) -> (),
}

local Director = {}
Director.__index = Director

type Fields = {
	_deps: Dependencies,
	_agents: { [string]: Agent },
	_noises: { Types.Noise },
	_fights: { [string]: number }, -- humans and when they were last hurt
	_corpses: { [string]: number },
	_faults: { [string]: boolean },
	_positions: { [string]: Vec.Vec },
	_living: { [string]: { Body } }, -- by faction, this update
	_cells: { [number]: { string } }, -- agents by place, for separation
	_attackers: { [string]: number }, -- infected now hitting each body
	_reducedNav: Navigator.Settings,
	_nextTiersAt: number,
	_pathsRunning: number,
	_pathsThisUpdate: number,
	_spawned: number,
	_enabled: boolean,
	_context: Types.Context,
}
export type Director = typeof(setmetatable({} :: Fields, Director))

local function positionOf(self: Director, body: Body): Vec.Vec?
	return self._positions[body.id] or self._deps.engine.position(body)
end

local function halt(self: Director, agent: Agent)
	if agent.nav.goal then
		Navigator.cancel(agent.nav)
		self._deps.engine.stop(agent.body)
	end
end

local function faction(self: Director, body: Body): string?
	local class = self._deps.classOf(body.classId)
	return class and class.faction
end

local function perceive(self: Director, agent: Agent, wanted: string, range: number): { Types.Sighting }
	local me = positionOf(self, agent.body)
	local found: { Types.Sighting } = {}
	if not me then
		return found
	end
	for _, body in self._living[wanted] or {} do
		if body ~= agent.body and body.state.health > 0 then
			local position = positionOf(self, body)
			local distance = if position then Vec.distance(me, position) else math.huge
			if position and distance <= range then
				table.insert(found, { body = body, position = position, distance = distance })
			end
		end
	end
	table.sort(found, function(a: Types.Sighting, b: Types.Sighting)
		return if a.distance == b.distance then a.body.id < b.body.id else a.distance < b.distance
	end)
	-- Sight checks cost rays, so only the nearest few are tested.
	local visible: { Types.Sighting } = {}
	local settings = self._deps.settings
	local checks = if agent.full then settings.sightChecks else settings.reducedSightChecks
	for index = 1, math.min(#found, checks) do
		if self._deps.engine.lineOfSight(agent.body, found[index].body) then
			table.insert(visible, found[index])
		end
	end
	return visible
end

local function noiseFor(self: Director, agent: Agent, range: number): Types.Noise?
	local me = positionOf(self, agent.body)
	local now = self._deps.now()
	for index = #self._noises, 1, -1 do -- newest first
		local noise = self._noises[index]
		if
			me
			and noise.bodyId ~= agent.body.id
			and now - noise.at <= self._deps.settings.noiseSeconds
			and (agent.unreachable[noise.bodyId] or 0) <= now
			and Vec.distance(me, noise.position) <= range
		then
			return noise
		end
	end
	return nil
end

-- Hitting one target from every side at once would be neither fair nor readable.
local function hasFreePlace(self: Director, targetId: string): boolean
	return (self._attackers[targetId] or 0) < self._deps.settings.attackSlots
end

local function mayAttack(self: Director, targetId: string): boolean
	if not hasFreePlace(self, targetId) then
		return false
	end
	self._attackers[targetId] = (self._attackers[targetId] or 0) + 1
	return true
end

function Director.new(deps: Dependencies): Director
	local reducedNav: any = table.clone(deps.settings.nav)
	reducedNav.replanInterval = deps.settings.reducedPathInterval
	reducedNav.clearInterval = deps.settings.reducedInterval
	local self: Director = setmetatable(
		{
			_deps = deps,
			_agents = {},
			_noises = {},
			_fights = {},
			_corpses = {},
			_faults = {},
			_positions = {},
			_living = {},
			_cells = {},
			_attackers = {},
			_reducedNav = reducedNav,
			_nextTiersAt = 0,
			_pathsRunning = 0,
			_pathsThisUpdate = 0,
			_spawned = 0,
			_enabled = true,
		} :: any,
		Director
	) :: any

	self._context = {
		settings = deps.settings,
		space = deps.space,
		weapons = deps.weapons,
		now = deps.now(),
		random = deps.random,
		combat = deps.combat,
		position = function(body)
			return positionOf(self, body)
		end,
		bodyById = function(bodyId)
			return deps.registry:get(bodyId)
		end,
		classOf = deps.classOf,
		perceive = function(agent, wanted, range)
			return perceive(self, agent, wanted, range)
		end,
		lineOfSight = deps.engine.lineOfSight,
		lineOfFire = deps.engine.lineOfFire,
		reach = deps.engine.reach,
		mayAttack = function(targetId)
			return mayAttack(self, targetId)
		end,
		hasFreePlace = function(targetId)
			return hasFreePlace(self, targetId)
		end,
		clearPath = deps.engine.clearPath,
		noiseFor = function(agent, range)
			return noiseFor(self, agent, range)
		end,
		enter = function(agent: Agent, state: string)
			agent.state = state
		end,
		phase = function(agent, phase)
			deps.engine.setPhase(agent.body, phase)
		end,
		go = function(agent: Agent, goal: Vec.Vec, speed: number)
			agent.speed = speed
			Navigator.setGoal(agent.nav, deps.settings.nav, goal)
		end,
		halt = function(agent)
			halt(self, agent)
		end,
		face = function(agent, point)
			deps.engine.face(agent.body, point)
		end,
	}
	return self
end

-- AIHandoff driver ----------------------------------------------------------------------

function Director.start(self: Director, body: Body, lease: AIHandoff.Lease)
	local position = self._deps.engine.position(body)
	local class = self._deps.classOf(body.classId)
	if not position or not class then
		self._deps.log(`AI not started for {body.id}: no rig or class`)
		return
	end
	self._spawned += 1
	local agent: Agent = {
		body = body,
		lease = lease,
		faction = class.faction,
		home = position,
		state = "Idle",
		dormant = false,
		full = class.faction ~= "Infected", -- infected get a place at the next update
		nextMoveAt = 0,
		nav = Navigator.new(),
		speed = 0,
		targetId = nil,
		-- Spread first decisions so agents never all think in the same update.
		nextThinkAt = self._deps.now() + (self._spawned % 8) * self._deps.settings.thinkInterval / 8,
		hurtBy = {},
		unreachable = {},
		lastSeen = nil,
		wanderAt = 0,
		reactAt = 0,
		burstLeft = self._deps.settings.human.burst,
		nextShotAt = 0,
		nextReachAt = 0,
		windupEndsAt = nil,
		recoverUntil = nil,
		circleUntil = 0,
		circleSide = if self._spawned % 2 == 0 then 1 else -1,
	}
	self._agents[body.id] = agent
	self._nextTiersAt = 0
	-- A released body must not carry on with its former owner's movement.
	self._deps.engine.stop(body)
	self._deps.engine.setControlled(body, true)
end

-- Called the moment the body stops being AI's: nothing of the old agent survives.
function Director.stop(self: Director, body: Body)
	local agent = self._agents[body.id]
	if not agent then
		return
	end
	self._agents[body.id] = nil
	Navigator.cancel(agent.nav)
	self._deps.engine.stop(body)
	self._deps.engine.setPhase(body, nil)
	self._deps.engine.setControlled(body, false)
end

-- World events --------------------------------------------------------------------------

function Director.shot(self: Director, body: Body)
	local position = self._deps.engine.position(body)
	if not position then
		return
	end
	for index, noise in self._noises do
		if noise.bodyId == body.id then
			table.remove(self._noises, index)
			break
		end
	end
	table.insert(self._noises, { bodyId = body.id, position = position, at = self._deps.now() })
	while #self._noises > self._deps.settings.maxNoises do
		table.remove(self._noises, 1)
	end
end

function Director.damaged(self: Director, attackerId: string, targetId: string, amount: number)
	local now = self._deps.now()
	local target = self._deps.registry:get(targetId)
	if target and amount > 0 and faction(self, target) == "Human" then
		self._fights[targetId] = now -- a player's host has no agent, but counts too
	end
	local agent = self._agents[targetId]
	if not agent then
		return
	end
	local entry = agent.hurtBy[attackerId]
	local recent = entry ~= nil and now - entry.at <= self._deps.settings.walker.memorySeconds
	agent.hurtBy[attackerId] = { amount = amount + (if recent and entry then entry.amount else 0), at = now }
	agent.nextThinkAt = math.min(agent.nextThinkAt, now)
end

-- Update --------------------------------------------------------------------------------

local function requestPath(self: Director, agent: Agent, goal: Vec.Vec, token: number): boolean
	local settings = self._deps.settings
	if
		self._pathsRunning >= settings.maxConcurrentPaths
		or self._pathsThisUpdate >= settings.maxPathsPerUpdate
	then
		return false
	end
	self._pathsRunning += 1
	self._pathsThisUpdate += 1
	local lease, done = agent.lease, false
	self._deps.engine.computePath(agent.body, goal, function(waypoints)
		if done then
			return
		end
		done = true
		self._pathsRunning -= 1
		-- The body may have changed hands while the path was computed.
		if self._agents[lease.bodyId] == agent and self._deps.handoff:isCurrent(lease) then
			Navigator.deliver(agent.nav, settings.nav, token, waypoints)
		end
	end)
	return true
end

local function cellAt(x: number, z: number): number
	return x * 65536 + z
end

-- A push away from agents standing too close on the same floor.
local function separation(self: Director, agent: Agent, me: Vec.Vec): Vec.Vec
	local settings = self._deps.settings
	local radius = settings.separationRadius
	local push = Vec.new(0, 0, 0)
	local cx, cz = me.x // radius, me.z // radius
	for x = cx - 1, cx + 1 do
		for z = cz - 1, cz + 1 do
			for _, id in self._cells[cellAt(x, z)] or {} do
				local position = self._positions[id]
				local distance = if position then Vec.flat(me, position) else radius
				if
					id ~= agent.body.id
					and self._agents[id]
					and distance < radius
					and math.abs(me.y - position.y) <= settings.nav.levelHeight
				then
					local away = Vec.toward(position, me)
					if distance < 0.1 then
						-- Exactly overlapping: any direction that differs between the two.
						local side = if agent.body.id < id then 1 else -1
						away = Vec.new(side, 0, 0)
					end
					push = Vec.add(push, Vec.scale(away, (radius - distance) / radius))
				end
			end
		end
	end
	return push
end

local function unreachable(self: Director, agent: Agent)
	local now = self._deps.now()
	local key = agent.targetId
	if not key then
		local noise = noiseFor(self, agent, self._deps.settings.walker.hearingRange)
		key = if noise then noise.bodyId else nil
	end
	if key then
		agent.unreachable[key] = now + self._deps.settings.unreachableSeconds
	end
	agent.targetId = nil
	agent.lastSeen = nil
	agent.state = "Idle"
	agent.nextThinkAt = now
	self._deps.engine.stop(agent.body)
end

local function move(self: Director, agent: Agent, me: Vec.Vec, now: number)
	local engine, settings = self._deps.engine, self._deps.settings
	if now < agent.nextMoveAt then
		return
	elseif not agent.full then
		agent.nextMoveAt = now + settings.reducedMoveInterval
	end
	local navigation = if agent.full then settings.nav else self._reducedNav
	local status = Navigator.step(agent.nav, navigation, me, now, {
		clear = function(goal)
			return engine.clearPath(agent.body, goal)
		end,
		move = function(point, _final)
			local target = point
			if Vec.flat(me, point) > 2 then
				target = Vec.add(point, Vec.scale(separation(self, agent, me), 3))
			end
			engine.moveTo(agent.body, target, agent.speed)
		end,
		jump = function()
			engine.jump(agent.body)
		end,
		requestPath = function(goal, token)
			return requestPath(self, agent, goal, token)
		end,
	})
	if status == "unreachable" then
		unreachable(self, agent)
	elseif status == "arrived" then
		halt(self, agent)
	end
end

local function removeCorpses(self: Director, now: number)
	local deps = self._deps
	local dead: { { id: string, at: number } } = {}
	local seen: { [string]: boolean } = {}
	for _, body in deps.registry:all() do
		if body.state.health <= 0 then
			seen[body.id] = true
			self._corpses[body.id] = self._corpses[body.id] or now
			if not deps.keepCorpse(body) then
				table.insert(dead, { id = body.id, at = self._corpses[body.id] })
			end
		end
	end
	for id in self._corpses do
		if not seen[id] then
			self._corpses[id] = nil
		end
	end
	table.sort(dead, function(a: { id: string, at: number }, b: { id: string, at: number })
		return if a.at == b.at then a.id < b.id else a.at < b.at
	end)
	for index, corpse in dead do
		-- Oldest first: too old, or more than the arena may hold.
		if now - corpse.at >= deps.settings.corpseSeconds or #dead - index >= deps.settings.maxCorpses then
			self._corpses[corpse.id] = nil
			deps.removeBody(corpse.id)
		end
	end
end

local function isDormant(
	self: Director,
	agent: Agent,
	me: Vec.Vec,
	observers: { Vec.Vec },
	now: number
): boolean
	local settings = self._deps.settings
	if #observers == 0 then
		return false
	end
	for _, entry in agent.hurtBy do
		if now - entry.at <= settings.walker.memorySeconds then
			return false
		end
	end
	for _, position in observers do
		if Vec.flat(me, position) <= settings.dormantDistance then
			return false
		end
	end
	return true
end

local function step(
	self: Director,
	agent: Agent,
	me: Vec.Vec,
	observers: { Vec.Vec },
	now: number,
	due: boolean
)
	local deps, settings = self._deps, self._deps.settings
	local id = agent.body.id
	local dormant = isDormant(self, agent, me, observers, now)
	if dormant and not agent.dormant then
		halt(self, agent)
		agent.windupEndsAt = nil
		deps.engine.setPhase(agent.body, nil)
	end
	agent.dormant = dormant

	local brain: any = if agent.faction == "Infected" then WalkerBrain else HumanBrain
	if due then
		agent.nextThinkAt = now
			+ (
				if dormant
					then settings.dormantInterval
					elseif agent.full then settings.thinkInterval
					else settings.reducedInterval
			)
		if not dormant then
			brain.think(self._context, agent)
		end
	end
	-- Acting may kill this agent or its target.
	if dormant or self._agents[id] ~= agent then
		return
	end
	brain.act(self._context, agent)
	if self._agents[id] ~= agent then
		return
	end
	if agent.nav.goal then
		move(self, agent, me, now)
	elseif not agent.windupEndsAt then
		local push = separation(self, agent, me)
		if push.x * push.x + push.z * push.z > 0.25 then
			deps.engine.moveTo(agent.body, Vec.add(me, Vec.scale(push, 3)), 6)
		end
	end
end

-- Hurt a moment ago, or after somebody.
local function isEngaged(self: Director, agent: Agent, now: number): boolean
	if agent.targetId or agent.windupEndsAt then
		return true
	end
	for _, entry in agent.hurtBy do
		if now - entry.at <= self._deps.settings.walker.memorySeconds then
			return true
		end
	end
	return false
end

local function assignTiers(self: Director, observers: { Vec.Vec }, now: number)
	local settings = self._deps.settings
	if now < self._nextTiersAt then
		return
	end
	self._nextTiersAt = now + settings.tierInterval
	local entries: { Tiers.Entry } = {}
	for id, agent in self._agents do
		local me = self._positions[id]
		if agent.faction == "Infected" and me then
			local distance = if #observers == 0 then 0 else math.huge
			for _, position in observers do
				distance = math.min(distance, Vec.distance(me, position))
			end
			if isEngaged(self, agent, now) then
				distance -= settings.combatPriority
			end
			table.insert(entries, { id = id, value = distance, holds = agent.full })
		end
	end
	local chosen = Tiers.choose(entries, settings.maxFull, settings.tierMargin)
	for _, entry in entries do
		local agent = self._agents[entry.id]
		if chosen[entry.id] and not agent.full then
			agent.nextThinkAt = math.min(agent.nextThinkAt, now + settings.thinkInterval)
			agent.nextMoveAt = now
		end
		agent.full = chosen[entry.id] == true
	end
end

-- Call every settings.updateInterval.
function Director.update(self: Director)
	local deps, settings = self._deps, self._deps.settings
	local now = deps.now()
	removeCorpses(self, now)
	if not self._enabled then
		return
	end
	self._context.now = now
	self._pathsThisUpdate = 0

	table.clear(self._positions)
	table.clear(self._cells)
	table.clear(self._attackers)
	self._living = { Human = {}, Infected = {} }
	local radius = settings.separationRadius
	for _, body in deps.registry:all() do
		local position = if body.state.health > 0 then deps.engine.position(body) else nil
		local side = self._living[faction(self, body) or ""]
		if position and side then
			self._positions[body.id] = position
			table.insert(side, body)
			local agent = self._agents[body.id]
			if agent then
				local key = cellAt(position.x // radius, position.z // radius)
				self._cells[key] = self._cells[key] or {}
				table.insert(self._cells[key], body.id)
				local hitting = agent.windupEndsAt or (agent.recoverUntil and now < agent.recoverUntil)
				if hitting and agent.targetId then
					self._attackers[agent.targetId] = (self._attackers[agent.targetId] or 0) + 1
				end
			end
		end
	end

	local ids: { string } = {}
	for id, agent in self._agents do
		if deps.handoff:isCurrent(agent.lease) then
			table.insert(ids, id)
		else
			self._agents[id] = nil
		end
	end
	-- Longest waiting first, so a cap on decisions cannot starve anyone.
	table.sort(ids, function(a: string, b: string)
		local left = (self._agents[a] :: Agent).nextThinkAt :: number
		local right = (self._agents[b] :: Agent).nextThinkAt :: number
		return if left == right then a < b else left < right
	end)

	local observers = deps.observers()
	assignTiers(self, observers, now)
	local thought = 0
	for _, id in ids do
		local agent = self._agents[id]
		if not agent or not deps.handoff:isCurrent(agent.lease) then
			continue
		end
		local me = self._positions[id]
		if not me or agent.body.state.health <= 0 then
			continue
		end
		local due = now >= agent.nextThinkAt and thought < settings.maxThinksPerUpdate
		if due then
			thought += 1
		end
		-- One faulty agent must not stop the others.
		local ok, err = pcall(step, self, agent, me, observers, now, due)
		if not ok and not self._faults[id] then
			self._faults[id] = true
			deps.log(`AI step failed for {id}: {err}`)
		end
	end
end

-- Freezes or resumes all behaviour without giving up leases. Studio tools use this.
function Director.setEnabled(self: Director, enabled: boolean)
	self._enabled = enabled
	if not enabled then
		for _, agent in self._agents do
			halt(self, agent)
			agent.windupEndsAt = nil
			self._deps.engine.setPhase(agent.body, nil)
		end
	end
end

function Director.isEnabled(self: Director): boolean
	return self._enabled
end

-- Whether another living body of this faction fits the configured budget.
function Director.canSpawn(self: Director, wanted: string): boolean
	local limit = if wanted == "Infected"
		then self._deps.settings.maxZombies
		else self._deps.settings.maxHumans
	local count = 0
	for _, body in self._deps.registry:all() do
		if body.state.health > 0 and faction(self, body) == wanted then
			count += 1
		end
	end
	return count < limit
end

-- Whether taking this body out of the world now would be noticed in a fight.
function Director.isEngaged(self: Director, bodyId: string): boolean
	local agent = self._agents[bodyId]
	return agent ~= nil and isEngaged(self, agent, self._deps.now())
end

-- Where shots were heard recently.
function Director.alerts(self: Director): { Vec.Vec }
	local list: { Vec.Vec } = {}
	for _, noise in self._noises do
		if self._deps.now() - noise.at <= self._deps.settings.noiseSeconds then
			table.insert(list, noise.position)
		end
	end
	return list
end

-- Where humans, played or not, have been hurt a moment ago and are still alive.
function Director.fights(self: Director): { Vec.Vec }
	local list: { Vec.Vec } = {}
	for bodyId, at in self._fights do
		local body = self._deps.registry:get(bodyId)
		local position = if body and body.state.health > 0 then self._deps.engine.position(body) else nil
		if position and self._deps.now() - at <= self._deps.settings.fightSeconds then
			table.insert(list, position)
		else
			self._fights[bodyId] = nil
		end
	end
	return list
end

function Director.agent(self: Director, bodyId: string): Agent?
	return self._agents[bodyId]
end

export type Stats = {
	agents: number,
	full: number, -- infected thinking at the full rate
	reduced: number,
	paths: number,
	noises: number,
	corpses: number,
}

function Director.stats(self: Director): Stats
	local agents, corpses, full, reduced = 0, 0, 0, 0
	for _, agent in self._agents do
		agents += 1
		if agent.faction == "Infected" then
			if agent.full then
				full += 1
			else
				reduced += 1
			end
		end
	end
	for _ in self._corpses do
		corpses += 1
	end
	return {
		agents = agents,
		full = full,
		reduced = reduced,
		paths = self._pathsRunning,
		noises = #self._noises,
		corpses = corpses,
	}
end

return Director
