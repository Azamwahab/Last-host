--!strict
--[[
	Survivor behaviour. Civilians avoid threats; armed hosts fight with their own weapon
	and ammunition through the combat service. Nothing here creates ammunition or heals.
]]

local Types = require("./Types")
local Vec = require("./Vec")

type Agent = Types.Agent
type Context = Types.Context
type Sighting = Types.Sighting

local HumanBrain = {}

local FLEE_DIRECTIONS = 8

-- The equipped weapon, or nil for a civilian.
local function equipped(context: Context, agent: Agent): (string?, any)
	local id = agent.body.state.equipped
	return id, if id then context.weapons[id] else nil
end

local function hasAmmo(agent: Agent, weaponId: string): boolean
	local state = agent.body.state
	return (state.ammo[weaponId] or 0) > 0 or (state.reserve[weaponId] or 0) > 0
end

local function armed(agent: Agent): boolean
	for _, id in agent.body.state.equipment do
		if hasAmmo(agent, id) then
			return true
		end
	end
	return false
end

-- A point farther from every threat, preferring ones reachable in a straight line.
local function safety(context: Context, agent: Agent, me: Vec.Vec, threats: { Sighting }): Vec.Vec?
	local function clearance(point: Vec.Vec): number
		local nearest = math.huge
		for _, threat in threats do
			nearest = math.min(nearest, Vec.distance(point, threat.position))
		end
		return nearest
	end
	local settings, bounds = context.settings.human, context.space.bounds
	local current = clearance(me)
	local best: Vec.Vec?, bestScore = nil, current + 2 -- must be worth moving
	for index = 0, FLEE_DIRECTIONS - 1 do
		local angle = index / FLEE_DIRECTIONS * 2 * math.pi
		local point = Vec.new(
			me.x + math.cos(angle) * settings.fleeDistance,
			me.y,
			me.z + math.sin(angle) * settings.fleeDistance
		)
		if
			point.x >= bounds.minX
			and point.x <= bounds.maxX
			and point.z >= bounds.minZ
			and point.z <= bounds.maxZ
		then
			local score = clearance(point)
			if not context.clearPath(agent.body, point) then
				-- On an authored map such a point may be inside a wall; use its known spots.
				score *= if #context.space.points > 0 then 0 else 0.6
			end
			if score > bestScore then
				best, bestScore = point, score
			end
		end
	end
	-- Known spots lead round corners and up stairs, where a straight run cannot.
	for _, point in context.space.points do
		local distance = Vec.distance(me, point)
		if distance > 8 and distance <= context.settings.fleePointRange then
			local score = math.min(clearance(point), current + settings.fleeDistance) * 0.8 - distance * 0.05
			local way = Vec.toward(me, point)
			for _, threat in threats do
				local toThreat = Vec.toward(me, threat.position)
				if threat.distance < distance and way.x * toThreat.x + way.z * toThreat.z > 0.7 then
					score = 0 -- past an infected
				end
			end
			if score > bestScore then
				best, bestScore = point, score
			end
		end
	end
	return best
end

local function flee(
	context: Context,
	agent: Agent,
	me: Vec.Vec,
	threats: { Sighting },
	state: string
): boolean
	-- Keep a chosen destination until it is reached or a threat gets near it.
	local goal = agent.nav.goal
	if agent.state == state and goal and Vec.distance(me, goal) > 4 then
		local safe = true
		for _, threat in threats do
			safe = safe and Vec.distance(goal, threat.position) > context.settings.human.threatRadius
		end
		if safe then
			return true
		end
	end
	local point = safety(context, agent, me, threats)
	if not point then
		return false -- cornered
	end
	context.enter(agent, state)
	context.go(agent, point, context.settings.human.fleeSpeed)
	return true
end

local function patrol(context: Context, agent: Agent)
	local settings = context.settings.human
	context.enter(agent, "Patrol")
	if context.now < agent.wanderAt then
		return
	end
	agent.wanderAt = context.now + settings.idleDelay * (1 + context.random())
	local point = Vec.new(
		agent.home.x + (context.random() * 2 - 1) * settings.patrolRadius,
		agent.home.y,
		agent.home.z + (context.random() * 2 - 1) * settings.patrolRadius
	)
	if context.clearPath(agent.body, point) then
		context.go(agent, point, settings.walkSpeed * 0.6)
	end
end

function HumanBrain.think(context: Context, agent: Agent)
	local settings = context.settings.human
	local me = context.position(agent.body)
	if not me then
		return
	end
	local weaponId, weapon = equipped(context, agent)
	local threats = context.perceive(agent, "Infected", settings.sightRange)

	if #threats == 0 then
		agent.targetId = nil
		-- Top up while it is safe, from the body's own reserve only.
		if
			weaponId
			and weapon
			and (agent.body.state.ammo[weaponId] or 0) < weapon.magazine
			and (agent.body.state.reserve[weaponId] or 0) > 0
			and not agent.body.state.reload
		then
			context.combat:reloadAsAI(agent.lease)
		end
		patrol(context, agent)
		return
	end

	if not weaponId or not armed(agent) then
		agent.targetId = nil
		if not flee(context, agent, me, threats, "Flee") then
			context.enter(agent, "Cornered")
			context.halt(agent)
		end
		return
	end

	local near = 0
	for _, threat in threats do
		if threat.distance <= settings.threatRadius then
			near += 1
		end
	end
	local injured = agent.body.state.health <= agent.body.state.maxHealth * settings.retreatHealth

	-- Keep the current target unless another is clearly closer.
	local target = threats[1]
	for _, threat in threats do
		if threat.body.id == agent.targetId and threat.distance <= target.distance * 1.3 then
			target = threat
		end
	end
	if agent.targetId ~= target.body.id then
		agent.targetId = target.body.id
		agent.reactAt = context.now + settings.reactionTime
	end

	if (injured and near > 0) or near >= settings.outnumberedCount then
		if flee(context, agent, me, threats, "Retreat") then
			return
		end
	end

	if (agent.body.state.ammo[weaponId] or 0) <= 0 then
		if (agent.body.state.reserve[weaponId] or 0) > 0 then
			if not agent.body.state.reload then
				context.combat:reloadAsAI(agent.lease)
			end
			if near == 0 or not flee(context, agent, me, threats, "Reload") then
				context.enter(agent, "Reload")
				context.halt(agent)
			end
		else
			for _, other in agent.body.state.equipment do
				if other ~= weaponId and hasAmmo(agent, other) then
					context.combat:equipAsAI(agent.lease, other)
					return
				end
			end
		end
		return
	end

	if target.distance > settings.engageRange then
		context.enter(agent, "Approach")
		context.go(agent, target.position, settings.walkSpeed)
		return
	end
	context.enter(agent, "Engage")
	if target.distance < settings.preferredRange * 0.5 then
		local back = Vec.add(me, Vec.scale(Vec.toward(target.position, me), 6))
		if context.clearPath(agent.body, back) then
			context.go(agent, back, settings.walkSpeed)
			return
		end
	end
	if context.lineOfFire(agent.body, target.body) then
		context.halt(agent)
	else
		-- Something is in the way: step sideways instead of shooting into it.
		local forward = Vec.toward(me, target.position)
		local side = if context.random() < 0.5 then 1 else -1
		context.go(
			agent,
			Vec.new(me.x - forward.z * 6 * side, me.y, me.z + forward.x * 6 * side),
			settings.walkSpeed
		)
	end
end

function HumanBrain.act(context: Context, agent: Agent)
	if agent.state ~= "Engage" then
		return
	end
	local settings = context.settings.human
	local targetId = agent.targetId
	local target = if targetId then context.bodyById(targetId) else nil
	local position = if target then context.position(target) else nil
	if not target or not position or target.state.health <= 0 then
		agent.targetId = nil
		agent.nextThinkAt = context.now
		return
	end
	context.face(agent, position)
	if context.now < agent.reactAt or context.now < agent.nextShotAt or agent.body.state.reload then
		return
	end
	if not context.lineOfFire(agent.body, target) then
		agent.nextShotAt = context.now + settings.burstPause
		return
	end
	local result = context.combat:fireAsAI(agent.lease, position)
	if result.ok then
		agent.burstLeft -= 1
		if agent.burstLeft <= 0 then
			agent.burstLeft = settings.burst
			agent.nextShotAt = context.now + settings.burstPause
		end
	elseif result.code == "Empty" then
		context.combat:reloadAsAI(agent.lease)
		agent.nextThinkAt = context.now
	end
end

return HumanBrain
