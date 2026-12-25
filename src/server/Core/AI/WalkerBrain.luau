--!strict
--[[
	Walker behaviour: wander, investigate noise, pursue, and attack with a readable wind-up
	and recovery. Damage goes through CombatService.meleeAsAI, which rechecks everything.
	Players get no special priority. An infected that finds every attack place at its target
	taken does not queue: it moves around the target until a place is free.
]]

local Types = require("./Types")
local Vec = require("./Vec")

type Agent = Types.Agent
type Context = Types.Context

local WalkerBrain = {}

local REACH_INTERVAL = 0.3

-- Recent damage from an attacker, fading to nothing over the memory time.
local function grudge(context: Context, agent: Agent, bodyId: string): number
	local entry = agent.hurtBy[bodyId]
	if not entry then
		return 0
	end
	local left = 1 - (context.now - entry.at) / context.settings.walker.memorySeconds
	if left <= 0 then
		agent.hurtBy[bodyId] = nil
		return 0
	end
	return math.min(1, entry.amount / context.settings.walker.damageForFullThreat) * left
end

local function score(context: Context, agent: Agent, bodyId: string, distance: number): number
	local settings = context.settings.walker
	local weights = settings.weights
	local noise = context.noiseFor(agent, settings.hearingRange)
	return weights.proximity * math.max(0, 1 - distance / settings.sightRange)
		+ weights.damage * grudge(context, agent, bodyId)
		+ weights.noise * (if noise and noise.bodyId == bodyId then 1 else 0)
end

local function chooseTarget(context: Context, agent: Agent, me: Vec.Vec): (string?, Vec.Vec?, boolean)
	local settings = context.settings.walker
	local candidates: { [string]: { position: Vec.Vec, distance: number, visible: boolean } } = {}
	for _, sighting in context.perceive(agent, "Human", settings.sightRange) do
		candidates[sighting.body.id] =
			{ position = sighting.position, distance = sighting.distance, visible = true }
	end
	-- Whoever hurt it is a candidate even when out of sight, as is the current target.
	local remembered: { string } = {}
	for id in agent.hurtBy do
		table.insert(remembered, id)
	end
	if agent.targetId then
		table.insert(remembered, agent.targetId)
	end
	for _, id in remembered do
		local body = context.bodyById(id)
		local position = if body then context.position(body) else nil
		if not candidates[id] and body and position and body.state.health > 0 then
			local recent = agent.lastSeen
				and id == agent.targetId
				and context.now - agent.lastSeen.at <= settings.loseSightSeconds
			if recent or grudge(context, agent, id) > 0 then
				candidates[id] =
					{ position = position, distance = Vec.distance(me, position), visible = false }
			end
		end
	end

	local bestId: string?, best = nil, 0
	local currentScore = 0
	local ids: { string } = {}
	for id in candidates do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		if (agent.unreachable[id] or 0) <= context.now then
			local value = score(context, agent, id, candidates[id].distance)
			if id == agent.targetId then
				currentScore = value
			end
			if value > best or not bestId then
				bestId, best = id, value
			end
		end
	end
	-- Switch only for a clearly better target.
	local current = agent.targetId
	if
		current
		and candidates[current]
		and (agent.unreachable[current] or 0) <= context.now
		and best <= currentScore * settings.switchMargin
	then
		bestId = current
	end
	if not bestId then
		return nil, nil, false
	end
	return bestId, candidates[bestId].position, candidates[bestId].visible
end

local function wander(context: Context, agent: Agent)
	local settings = context.settings.walker
	context.enter(agent, "Wander")
	if context.now < agent.wanderAt then
		return
	end
	agent.wanderAt = context.now + settings.wanderDelay * (1 + context.random())
	local point = Vec.new(
		agent.home.x + (context.random() * 2 - 1) * settings.wanderRadius,
		agent.home.y,
		agent.home.z + (context.random() * 2 - 1) * settings.wanderRadius
	)
	if context.clearPath(agent.body, point) then
		context.go(agent, point, settings.wanderSpeed)
	end
end

local function busy(context: Context, agent: Agent): boolean
	return agent.windupEndsAt ~= nil or (agent.recoverUntil ~= nil and context.now < agent.recoverUntil)
end

function WalkerBrain.think(context: Context, agent: Agent)
	local settings = context.settings.walker
	local me = context.position(agent.body)
	if not me or busy(context, agent) then
		return
	end
	local targetId, position, visible = chooseTarget(context, agent, me)
	if targetId and position then
		if targetId ~= agent.targetId then
			agent.targetId = targetId
			agent.lastSeen = { position = position, at = context.now }
			agent.circleUntil = 0
		end
		if visible then
			agent.lastSeen = { position = position, at = context.now }
		end
		if context.now < agent.circleUntil then
			return
		end
		context.enter(agent, "Chase")
		context.go(agent, position, settings.chaseSpeed)
		return
	end

	local lost = agent.targetId
	agent.targetId = nil
	local noise = context.noiseFor(agent, settings.hearingRange)
	local destination: Vec.Vec? = if noise then noise.position else nil
	if not destination and lost and agent.lastSeen then
		destination = agent.lastSeen.position
	end
	if destination then
		context.enter(agent, "Investigate")
		context.go(agent, destination, settings.chaseSpeed)
	elseif agent.state ~= "Investigate" or not agent.nav.goal or Vec.distance(me, agent.nav.goal) <= 4 then
		wander(context, agent)
	end
end

-- Heads for another side of the target. False if both ways are blocked.
local function circle(context: Context, agent: Agent, me: Vec.Vec, at: Vec.Vec): boolean
	local settings = context.settings.walker
	local angle = math.atan2(me.z - at.z, me.x - at.x)
	agent.circleUntil = context.now + settings.circleSeconds * (1 + context.random() * 0.5)
	for _ = 1, 2 do
		local turned = angle + agent.circleSide * (1.1 + context.random() * 0.5)
		local point = Vec.new(
			at.x + math.cos(turned) * settings.circleRadius,
			me.y,
			at.z + math.sin(turned) * settings.circleRadius
		)
		if context.clearPath(agent.body, point) then
			context.enter(agent, "Circle")
			context.go(agent, point, settings.circleSpeed)
			return true
		end
		agent.circleSide = -agent.circleSide
	end
	return false
end

function WalkerBrain.act(context: Context, agent: Agent)
	local settings = context.settings.walker
	local class = context.classOf(agent.body.classId)
	local attack = class and class.attack
	if not attack then
		return
	end
	local recover = agent.recoverUntil
	if recover then
		if context.now < recover then
			return
		end
		agent.recoverUntil = nil
		context.phase(agent, nil)
		agent.nextThinkAt = context.now
	end

	local targetId = agent.targetId
	local target = if targetId then context.bodyById(targetId) else nil
	local me = context.position(agent.body)
	local at = if target then context.position(target) else nil

	if agent.windupEndsAt then
		if at then
			context.face(agent, at)
		end
		if context.now >= agent.windupEndsAt then
			agent.windupEndsAt = nil
			if targetId then
				-- Range, obstruction, target and lease are all checked again here.
				context.combat:meleeAsAI(agent.lease, targetId)
			end
			agent.recoverUntil = context.now + settings.recovery
			context.enter(agent, "Recover")
			context.phase(agent, "recover")
		end
		return
	end

	if not target or not me or not at or target.state.health <= 0 then
		if targetId then
			agent.targetId = nil
			agent.nextThinkAt = context.now
			context.halt(agent)
		end
		return
	end
	local distance = Vec.distance(me, at)
	if not context.hasFreePlace(target.id) then
		if context.now < agent.circleUntil then
			return
		elseif
			distance <= math.max(settings.circleRadius + 1, attack.range)
			and context.now >= agent.nextReachAt
			and circle(context, agent, me, at)
		then
			return
		end
	elseif agent.state == "Circle" then
		-- A place is free: the first one there gets it.
		agent.circleUntil = 0
		context.enter(agent, "Chase")
		context.go(agent, at, settings.chaseSpeed)
	end
	-- A target behind glass or on another floor is still chased, just not hit.
	if distance <= attack.range * 0.8 and context.now >= agent.nextReachAt then
		if not context.lineOfSight(agent.body, target) or not context.reach(agent.body, target) then
			agent.nextReachAt = context.now + REACH_INTERVAL
			return
		end
		context.halt(agent)
		context.face(agent, at)
		-- Start early enough that hits, not wind-ups, are spaced by the attack interval.
		if context.now + settings.windup >= agent.body.state.nextFireAt and context.mayAttack(target.id) then
			agent.windupEndsAt = context.now + settings.windup
			context.enter(agent, "Windup")
			context.phase(agent, "windup")
		end
	end
end

return WalkerBrain
