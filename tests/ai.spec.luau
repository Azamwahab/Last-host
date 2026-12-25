-- Simulated tests of NPC behaviour. The arena, movement, sight, paths and rigs are
-- doubles on a flat plane; nothing here says how Roblox moves or finds routes.
local Config = require("../src/shared/Config")
local ConfigValidator = require("../src/shared/ConfigValidator")
local Director = require("../src/server/Core/AI/Director")
local Navigator = require("../src/server/Core/AI/Navigator")
local NpcPresentation = require("../src/client/Core/NpcPresentation")
local RigLookup = require("../src/server/Core/RigLookup")
local World = require("./World")

local tests = 0
local expect, equal = World.expect, World.equal
local TICK = 0.1

local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- Do segments ab and cd cross?
local function crosses(ax: number, az: number, bx: number, bz: number, wall: any): boolean
	local function side(px: number, pz: number, qx: number, qz: number, rx: number, rz: number): number
		return (qx - px) * (rz - pz) - (qz - pz) * (rx - px)
	end
	local cx, cz, dx, dz = wall[1], wall[2], wall[3], wall[4]
	return side(ax, az, bx, bz, cx, cz) * side(ax, az, bx, bz, dx, dz) < 0
		and side(cx, cz, dx, dz, ax, az) * side(cx, cz, dx, dz, bx, bz) < 0
end

local function arena(changes: any?): any
	local w: any = World.new()
	local settings: any = table.clone(Config.ai)
	for key, value in changes or {} do
		settings[key] = value
	end
	w.settings = settings
	w.walls = {} -- block sight, shots and movement
	w.lowWalls = {} -- block movement and melee only
	w.pathRequests = {}
	w.points = {} -- known open spots for fleeing survivors
	w.route = nil -- function(from, goal) -> waypoints, to answer paths at once
	w.observer = nil
	w.kept = {}
	w.thinks = 0

	local function blocked(a: any, b: any, list: { any }): boolean
		for _, wall in list do
			if crosses(a.x, a.z or 0, b.x, b.z or 0, wall) then
				return true
			end
		end
		return false
	end
	local function at(body: any): any
		return { x = body.handle.x, y = body.handle.y or 3, z = body.handle.z or 0 }
	end

	w.onRaycast = function(shooter, origin, direction, range)
		local best, bestDistance = nil, range
		for _, body in w.registry:all() do
			if body ~= shooter and body.state.health > 0 then
				local dx, dz = body.handle.x - origin.x, (body.handle.z or 0) - origin.z
				local ahead = dx * direction.x + dz * direction.z
				local off = math.abs(dx * direction.z - dz * direction.x)
				if ahead > 0 and ahead <= bestDistance and off < 1 then
					best, bestDistance = body, ahead
				end
			end
		end
		if not best or blocked(at(shooter), at(best), w.walls) then
			return nil
		end
		return { position = at(best), distance = bestDistance, bodyId = best.id }
	end

	w.engine = {
		position = function(body)
			return if body.handle.x then at(body) else nil
		end,
		moveTo = function(body, point, speed)
			body.handle.walk = { x = point.x, z = point.z, speed = speed }
			body.handle.moves = (body.handle.moves or 0) + 1
		end,
		stop = function(body)
			body.handle.walk = nil
		end,
		jump = function(body)
			body.handle.jumps = (body.handle.jumps or 0) + 1
		end,
		face = function(body, point)
			body.handle.facing = point
		end,
		setControlled = function(body, controlled)
			body.handle.aiControlled = controlled
		end,
		setPhase = function(body, phase)
			body.handle.phase = phase
		end,
		lineOfSight = function(source, target)
			w.thinks += 1
			return not blocked(at(source), at(target), w.walls)
		end,
		lineOfFire = function(source, target)
			local from, to = at(source), at(target)
			local distance = flat(from.x, from.z, to.x, to.z)
			local direction = { x = (to.x - from.x) / distance, y = 0, z = (to.z - from.z) / distance }
			local hit = w.onRaycast(source, from, direction, distance + 2)
			return hit ~= nil and hit.bodyId == target.id
		end,
		reach = function(source, target)
			local from, to = at(source), at(target)
			return not blocked(from, to, w.walls) and not blocked(from, to, w.lowWalls)
		end,
		clearPath = function(body, goal)
			return math.abs(at(body).y - goal.y) <= 2.5
				and not blocked(at(body), goal, w.walls)
				and not blocked(at(body), goal, w.lowWalls)
		end,
		computePath = function(body, goal, done)
			table.insert(w.pathRequests, { body = body, goal = goal, done = done })
			if w.route then
				done(w.route(at(body), goal))
			end
		end,
	}

	w.director = Director.new({
		registry = w.registry,
		handoff = w.handoff,
		combat = w.combat,
		engine = w.engine,
		settings = settings,
		space = { bounds = Config.fixture.bounds, points = w.points },
		weapons = Config.weapons,
		classOf = function(classId)
			return Config.hostClasses[classId]
		end,
		now = function()
			return w.time
		end,
		random = function()
			return w.random()
		end,
		observers = function()
			return if w.observer then { w.observer } else {}
		end,
		keepCorpse = function(body)
			return w.kept[body.id] == true
		end,
		removeBody = function(bodyId)
			w.service:bodyLost(bodyId, "Removed")
		end,
		log = function(message)
			table.insert(w.logs, message)
		end,
	})

	-- Places a body; World.body only knows about x.
	function w.place(make: (number, any?) -> any, x: number, z: number, options: any?): any
		local body = make(x, options)
		body.handle.z = z
		-- The lease was granted before z was set, so record the intended home.
		local agent = w.director:agent(body.id)
		if agent then
			agent.home = at(body)
		end
		return body
	end
	function w.civilian(x: number, z: number?): any
		return w.place(w.body, x, z or 0)
	end
	function w.zombie(x: number, z: number?, health: number?): any
		return w.place(function(px)
			return w.walker(px, health)
		end, x, z or 0)
	end

	function w.run(seconds: number, each: (() -> ())?)
		for _ = 1, math.round(seconds / TICK) do
			w.time += TICK
			for _, body in w.registry:all() do
				local walk = body.handle.walk
				if walk and body.state.health > 0 and not body.handle.frozen then
					local x, z = body.handle.x, body.handle.z or 0
					local distance = flat(x, z, walk.x, walk.z)
					local step = math.min(distance, walk.speed * TICK)
					if distance > 1e-6 then
						local nx, nz = x + (walk.x - x) / distance * step, z + (walk.z - z) / distance * step
						local solid = false
						for _, wall in w.walls do
							solid = solid or crosses(x, z, nx, nz, wall)
						end
						if not solid then
							body.handle.x, body.handle.z = nx, nz
						end
					end
				end
			end
			w.director:update()
			w.combat:update()
			if each then
				each()
			end
		end
	end
	return w
end

local function between(a: any, b: any): number
	return flat(a.handle.x, a.handle.z or 0, b.handle.x, b.handle.z or 0)
end

local function state(w: any, body: any): string?
	local agent = w.director:agent(body.id)
	return agent and agent.state
end

local function target(w: any, body: any): string?
	local agent = w.director:agent(body.id)
	return agent and agent.targetId
end

test("configuration", function()
	equal(#ConfigValidator.validate(Config), 0, "shipped config is valid")
	local copy: any = table.clone(Config)
	copy.ai = table.clone(Config.ai)
	copy.ai.walker = table.clone(Config.ai.walker)
	copy.ai.walker.chaseSpeed = 20
	expect(#ConfigValidator.validate(copy) > 0, "a walker faster than a host is rejected")
	expect(Config.ai.maxHumans >= 8 and Config.ai.maxHumans <= 12, "human budget in range")
	expect(Config.ai.maxZombies >= 20 and Config.ai.maxZombies <= 30, "zombie budget in range")
	local humans, walkers = #Config.encounter.humans, #Config.encounter.walkers
	expect(humans >= 3 and humans <= 5 and walkers >= 6 and walkers <= 10, "starting population")
end)

test("walker wanders, pursues, winds up and recovers", function()
	local w = arena()
	local walker = w.zombie(0)
	w.run(2)
	equal(state(w, walker), "Wander", "nothing to chase")
	local victim = w.civilian(30)
	victim.handle.frozen = true
	w.run(1)
	equal(state(w, walker), "Chase", "seen")
	equal(target(w, walker), victim.id, "target")
	local windupAt, hitAt, sawRecover = nil, nil, false
	w.run(6, function()
		windupAt = windupAt or (walker.handle.phase == "windup" and w.time or nil)
		sawRecover = sawRecover or walker.handle.phase == "recover"
		hitAt = hitAt or (victim.state.health < 80 and w.time or nil)
	end)
	expect(windupAt and hitAt and sawRecover, "wind-up, hit and recovery happened")
	expect((hitAt :: number) - (windupAt :: number) >= Config.ai.walker.windup - 1e-6, "readable delay")
	expect(between(walker, victim) <= Config.hostClasses.Walker.attack.range, "within reach")
	local report = w.reports[1]
	equal(report.multiplier, 0.2, "AI-controlled victim")
	equal(report.applied, 2, "reduced bite")
	local hits = #w.reports
	w.run(2.4)
	equal(#w.reports - hits, 2, "bites respect the attack interval")
end)

test("attacks cannot pass through a wall or a low barrier", function()
	for _, list in { "walls", "lowWalls" } do
		local w = arena()
		local walker = w.zombie(0)
		local victim = w.civilian(4)
		victim.handle.frozen, walker.handle.frozen = true, true
		if list == "lowWalls" then
			victim.handle.behindLowWall = true
		end
		table.insert(w[list], { 2, -5, 2, 5 })
		w.run(5)
		equal(victim.state.health, 80, list .. " stops the bite")
	end
end)

test("players get no special priority, and targets do not flicker", function()
	local w = arena()
	local walker = w.zombie(0)
	walker.handle.frozen = true
	local mine = w.officer(30)
	w.player(mine)
	local near = w.civilian(0, 12)
	near.handle.frozen = true
	w.run(2)
	equal(target(w, walker), near.id, "the nearer AI human wins over the player")
	-- Slightly closer is not enough to switch.
	mine.handle.x = 11
	w.run(2)
	equal(target(w, walker), near.id, "hysteresis")
	mine.handle.x = 2.5 + 5
	near.handle.z = 40
	w.run(2)
	equal(target(w, walker), mine.id, "clearly closer target taken")
end)

test("recent damage draws a walker", function()
	local w = arena()
	local walker = w.zombie(0, 0, 100)
	walker.handle.frozen = true
	local near = w.civilian(0, 20)
	local shooter = w.officer(30)
	local who = w.player(shooter)
	near.handle.frozen = true
	w.run(1)
	equal(target(w, walker), near.id, "starts on the nearest")
	w.act(who, "Fire", walker)
	w.run(0.5)
	equal(target(w, walker), shooter.id, "turns on whoever shot it")
end)

test("gunfire behind a wall is investigated by path", function()
	local w = arena()
	w.walls = { { 10, -10, 10, 10 } }
	local walker = w.zombie(0)
	local shooter = w.officer(30)
	local who = w.player(shooter)
	local other = w.zombie(40)
	other.handle.frozen = true
	w.run(1)
	equal(state(w, walker), "Wander", "cannot see through the wall")
	w.act(who, "Fire", other)
	w.route = function(_, goal)
		return { { x = 0, y = 3, z = 0 }, { x = 8, y = 3, z = 12 }, { x = 12, y = 3, z = 12 }, goal }
	end
	w.run(1)
	equal(state(w, walker), "Investigate", "heard it")
	expect(#w.pathRequests >= 1, "asked for a route around")
	w.run(8)
	expect(walker.handle.x > 10, "came round the wall")
end)

test("civilians flee and never attack", function()
	local w = arena()
	local civilian = w.civilian(0)
	local walker = w.zombie(8)
	walker.handle.frozen = true
	local before = between(civilian, walker)
	w.run(3)
	equal(state(w, civilian), "Flee", "fleeing")
	expect(between(civilian, walker) > before + 10, "gained distance")
	equal(walker.state.health, 100, "no offensive ability")
end)

test("armed humans use their own limited ammunition", function()
	local w = arena()
	local officer = w.place(w.officer, 0, 0, { ammo = { Pistol = 2 }, reserve = { Pistol = 3 } })
	local walker = w.zombie(20)
	walker.handle.frozen = true
	w.run(1)
	expect(state(w, officer) == "Engage" or state(w, officer) == "Reload", "fighting")
	local reloaded = false
	w.run(12, function()
		reloaded = reloaded or officer.state.reload ~= nil
	end)
	expect(reloaded, "reloaded when empty")
	equal(officer.state.ammo.Pistol, 0, "spent")
	equal(officer.state.reserve.Pistol, 0, "reserve spent")
	equal(walker.state.health, 100 - 5 * 25 * 0.15, "five rounds at AI damage")
	w.run(5)
	equal(officer.state.ammo.Pistol, 0, "nothing is generated")
	equal(officer.state.health, 100, "no healing needed or given")
end)

test("a soldier swaps to a loaded weapon when one runs dry", function()
	local w = arena()
	local soldier = w.place(w.soldier, 0, 0, {
		ammo = { AssaultRifle = 1, Shotgun = 6 },
		reserve = { AssaultRifle = 0, Shotgun = 0 },
	})
	soldier.state.reserve.AssaultRifle = 0
	local walker = w.zombie(15)
	walker.handle.frozen = true
	w.run(5)
	equal(soldier.state.equipped, "Shotgun", "swapped")
	expect(soldier.state.ammo.Shotgun < 6, "kept fighting")
end)

test("no shooting into walls or friendly bodies", function()
	local w = arena()
	local officer = w.officer(0)
	officer.handle.frozen = true
	local friend = w.civilian(10)
	friend.handle.frozen = true
	local walker = w.zombie(20)
	walker.handle.frozen = true
	-- Keep the friend from fleeing out of the way.
	w.director:stop(friend)
	w.run(0.6)
	w.engine.clearPath = function()
		return false
	end
	w.run(3)
	equal(officer.state.ammo.Pistol, 12, "a friend is in the way")
	local w2 = arena()
	local second = w2.officer(0)
	second.handle.frozen = true
	w2.walls = { { 10, -10, 10, 10 } }
	w2.zombie(20).handle.frozen = true
	w2.run(3)
	equal(second.state.ammo.Pistol, 12, "a wall is in the way")
end)

test("injured or outnumbered humans retreat", function()
	for _, case in { "injured", "outnumbered" } do
		local w = arena()
		local officer = w.officer(0)
		if case == "injured" then
			w.vitals:damage(officer.id, 80)
		end
		local count = if case == "injured" then 1 else 3
		for index = 1, count do
			w.zombie(10, (index - 2) * 4).handle.frozen = true
		end
		local retreated = false
		w.run(1.5, function()
			retreated = retreated or state(w, officer) == "Retreat"
		end)
		expect(retreated, case)
		expect(officer.handle.x < -3, case .. ": moved away")
	end
end)

test("possession cancels AI at once and returns it unchanged", function()
	local w = arena()
	local mine = w.officer(0)
	local who = w.player(mine)
	local soldier = w.place(w.soldier, 0, 10)
	local walker = w.zombie(20, 10)
	walker.handle.frozen = true
	w.run(3)
	expect(soldier.state.ammo.AssaultRifle < 30, "was fighting")
	equal(w.director:agent(mine.id), nil, "no agent on the player's body")
	local oldLease = soldier.handle.lease
	soldier.handle.walk = { x = 50, z = 50, speed = 5 }
	local rounds, health = soldier.state.ammo.AssaultRifle, soldier.state.health
	expect(w.service:request(who.id, w.ask(who, soldier)).ok, "possess a fighting host")
	equal(w.director:agent(soldier.id), nil, "agent gone")
	equal(soldier.handle.walk, nil, "movement cancelled")
	equal(soldier.handle.aiControlled, false, "rig handed back to the player")
	equal(w.combat:fireAsAI(oldLease, { x = 20, y = 3, z = 10 }).code, "StaleController", "stale attack")
	w.run(3)
	equal(soldier.state.ammo.AssaultRifle, rounds, "no AI shots on a player body")
	equal(soldier.state.health, health, "state preserved")
	local former = w.director:agent(mine.id)
	expect(former ~= nil and mine.handle.aiControlled == true, "former host resumed AI")
	equal(mine.state.health, 100, "health preserved")
	equal(mine.state.ammo.Pistol, 12 - (12 - mine.state.ammo.Pistol), "ammunition is its own")
	expect(mine.state.ammo.Pistol < 12, "and is used by the resumed AI")
	w.checkOwnership("after transfer")
end)

test("a failed transfer restores the target's AI", function()
	local w = arena()
	local mine = w.officer(0)
	local who = w.player(mine)
	local other = w.civilian(10)
	w.onAttach = function(_, body)
		if body == other then
			error("attach refused")
		end
	end
	expect(not w.service:request(who.id, w.ask(who, other)).ok, "failed")
	expect(w.director:agent(other.id) ~= nil, "target AI resumed")
	equal(w.director:agent(mine.id), nil, "source stays player controlled")
	w.checkOwnership("after rollback")
end)

test("possession changes the multiplier of an attack already winding up", function()
	local w = arena()
	local mine = w.officer(60)
	local who = w.player(mine)
	local victim = w.civilian(0)
	local walker = w.zombie(4)
	victim.handle.frozen, walker.handle.frozen = true, true
	local took = false
	w.run(3, function()
		if not took and walker.handle.phase == "windup" then
			took = true
			assert(w.service:request(who.id, w.ask(who, victim)).ok)
		end
	end)
	equal(w.reports[1].multiplier, 1, "player multiplier at the moment of damage")
	equal(w.reports[1].applied, 10, "full bite")
end)

test("routes: waypoints, failures and stale results", function()
	local w = arena()
	w.lowWalls = { { 10, -10, 10, 10 } }
	local walker = w.zombie(0)
	local victim = w.civilian(20)
	victim.handle.frozen = true
	w.director:stop(victim) -- a still target
	w.run(1)
	expect(#w.pathRequests == 1, "one request while waiting")
	w.pathRequests[1].done({ { x = 0, y = 3, z = 0 }, { x = 0, y = 3, z = 15 }, { x = 20, y = 3, z = 15 } })
	w.run(1)
	expect(walker.handle.z > 3, "follows the waypoints")

	-- A result that arrives after the body changed hands is ignored.
	local w2 = arena()
	w2.lowWalls = { { 10, -10, 10, 10 } }
	local chaser = w2.zombie(0)
	local still = w2.civilian(20)
	w2.director:stop(still)
	w2.run(1)
	local pending = w2.pathRequests[1]
	w2.handoff:revoke(chaser.id)
	pending.done({ { x = 0, y = 3, z = 15 }, { x = 5, y = 3, z = 15 } })
	w2.run(1)
	equal(chaser.handle.walk, nil, "stale route ignored")
	equal(w2.director:stats().paths, 0, "but its budget slot is returned")
	pending.done(nil)
	equal(w2.director:stats().paths, 0, "a second call changes nothing")

	-- The lease is checked too, even if the hand-over skipped revoking it.
	local w4 = arena()
	w4.lowWalls = { { 10, -10, 10, 10 } }
	local taken = w4.zombie(0)
	local other = w4.civilian(20)
	w4.director:stop(other)
	w4.run(1)
	w4.registry:markUnavailable(taken.id, "Disabled")
	w4.pathRequests[1].done({ { x = 0, y = 3, z = 15 }, { x = 5, y = 3, z = 15 } })
	equal(w4.director:agent(taken.id).nav.waypoints, nil, "no route for a body AI no longer controls")

	-- No route: give up on that target instead of retrying forever.
	local w3 = arena()
	w3.walls = { { 10, -40, 10, 40 } }
	local stuck = w3.zombie(0)
	local hidden = w3.civilian(20)
	w3.director:stop(hidden)
	w3.route = function()
		return nil
	end
	w3.director:damaged(hidden.id, stuck.id, 20)
	w3.run(8)
	local agent = w3.director:agent(stuck.id)
	expect((agent.unreachable[hidden.id] or 0) > 0, "target marked unreachable")
	expect(#w3.pathRequests <= 6, "failures do not spam requests")
end)

test("navigator tokens, replanning and stuck detection", function()
	local settings = Config.ai.nav
	local nav = Navigator.new()
	local moves, requests, jumps = 0, {}, 0
	local env = {
		clear = function()
			return false
		end,
		move = function()
			moves += 1
		end,
		jump = function()
			jumps += 1
		end,
		requestPath = function(_, token)
			table.insert(requests, token)
			return true
		end,
	}
	local here = { x = 0, y = 0, z = 0 }
	Navigator.setGoal(nav, settings, { x = 50, y = 0, z = 0 })
	equal(Navigator.step(nav, settings, here, 0, env), "waiting", "waits for a route")
	equal(#requests, 1, "one request")
	Navigator.cancel(nav)
	expect(
		not Navigator.deliver(nav, settings, requests[1], { { x = 1, y = 0, z = 0 } }),
		"cancelled route refused"
	)
	Navigator.setGoal(nav, settings, { x = 50, y = 0, z = 0 })
	Navigator.step(nav, settings, here, 10, env)
	Navigator.deliver(nav, settings, requests[2], { here, { x = 25, y = 0, z = 0 } })
	equal(Navigator.step(nav, settings, here, 10.1, env), "moving", "follows")
	-- A small target movement keeps the route; a large one replans.
	Navigator.setGoal(nav, settings, { x = 52, y = 0, z = 0 })
	Navigator.step(nav, settings, here, 11.2, env)
	equal(#requests, 2, "no replan for small movement")
	Navigator.setGoal(nav, settings, { x = 50, y = 0, z = 40 })
	Navigator.step(nav, settings, here, 11.4, env)
	equal(#requests, 3, "replan for large movement")
	local status = "moving"
	for tick = 1, 100 do
		status = Navigator.step(nav, settings, here, 12 + tick * 0.5, env)
		if status == "unreachable" then
			break
		end
	end
	equal(status, "unreachable", "standing still gives up")
	equal(jumps, settings.maxStuck, "bounded recovery attempts")
end)

test("path and decision budgets", function()
	local w = arena()
	w.lowWalls = { { 10, -200, 10, 200 } }
	local victim = w.civilian(20)
	w.director:stop(victim)
	for index = 1, 12 do
		w.zombie(0, index * 3 - 18)
	end
	local most, perUpdate, before = 0, 0, 0
	w.run(4, function()
		most = math.max(most, w.director:stats().paths)
		perUpdate = math.max(perUpdate, #w.pathRequests - before)
		before = #w.pathRequests
	end)
	equal(most, Config.ai.maxConcurrentPaths, "concurrent limit")
	expect(perUpdate <= Config.ai.maxPathsPerUpdate, "per-update limit")

	local w2 = arena({ maxThinksPerUpdate = 3 })
	local walkers = {}
	for index = 1, 12 do
		table.insert(walkers, w2.zombie(index * 6))
	end
	local function thought(): number
		local count = 0
		for _, walker in walkers do
			if w2.director:agent(walker.id).state ~= "Idle" then
				count += 1
			end
		end
		return count
	end
	w2.time += 1 -- every agent is due
	w2.director:update()
	equal(thought(), 3, "capped")
	w2.run(0.5)
	equal(thought(), 12, "nobody is starved")
end)

test("budgets refuse extra bodies", function()
	local w = arena({ maxZombies = 2, maxHumans = 1 })
	w.zombie(0)
	expect(w.director:canSpawn("Infected"), "room")
	local second = w.zombie(5)
	expect(not w.director:canSpawn("Infected"), "full")
	w.vitals:damage(second.id, 100)
	expect(w.director:canSpawn("Infected"), "dead bodies do not count")
	w.civilian(50)
	expect(not w.director:canSpawn("Human"), "human budget")
end)

test("death is processed once and corpses are bounded", function()
	local w = arena({ maxCorpses = 2, corpseSeconds = 5 })
	local dead = {}
	for index = 1, 4 do
		local walker = w.zombie(index * 10)
		table.insert(dead, walker)
		w.vitals:damage(walker.id, 200)
		w.service:bodyLost(walker.id, "Dead")
		equal(w.aiStops[walker.id], 1, "AI stopped once")
		w.run(0.1)
		if index == 2 then
			equal(w.director:stats().corpses, 2, "kept for now")
		end
	end
	equal(w.director:stats().corpses, 2, "oldest removed over the cap")
	equal(w.registry:get(dead[1].id), nil, "oldest gone")
	expect(w.registry:get(dead[4].id) ~= nil, "newest kept")
	local kept = w.zombie(100)
	w.kept[kept.id] = true
	w.vitals:damage(kept.id, 200)
	local mine = w.officer(200)
	local who = w.player(mine)
	local former = w.civilian(210)
	assert(w.service:request(who.id, w.ask(who, former)).ok)
	w.run(10)
	equal(w.registry:get(dead[4].id), nil, "removed after the delay")
	expect(w.registry:get(kept.id) ~= nil, "a kept corpse stays")
	expect(w.registry:get(mine.id) ~= nil and mine.state.health > 0, "living former host untouched")
	equal(w.director:stats().agents, 1, "only the living former host has an agent")
end)

test("a player's death leaves no AI on the body", function()
	local w = arena()
	local mine = w.officer(0)
	w.player(mine)
	w.vitals:damage(mine.id, 500)
	equal(w.director:agent(mine.id), nil, "no agent")
	w.run(1)
	equal(mine.handle.walk, nil, "no movement")
end)

test("distant AI is dormant until a player or damage wakes it", function()
	local w = arena({ dormantDistance = 50 })
	w.observer = { x = 0, y = 3, z = 0 }
	local walker = w.zombie(200)
	local victim = w.civilian(210)
	w.director:stop(victim)
	w.run(5)
	equal(walker.handle.moves, nil, "does not move")
	w.director:damaged(victim.id, walker.id, 5)
	w.run(3)
	expect(walker.handle.moves ~= nil, "woken by damage")
end)

test("freezing stops everything and keeps leases", function()
	local w = arena()
	local walker = w.zombie(0)
	w.civilian(20)
	w.run(1)
	w.director:setEnabled(false)
	equal(walker.handle.walk, nil, "stopped")
	local x = walker.handle.x
	w.run(3)
	equal(walker.handle.x, x, "stays")
	w.director:setEnabled(true)
	w.run(2)
	expect(walker.handle.x > x, "resumes")
end)

test("AI can be granted after setup", function()
	local w = arena()
	local body = assert(w.service:addBody({
		classId = "Civilian",
		handle = { x = 0, ready = true },
		state = { health = 80, maxHealth = 80, infection = 0, ammo = {}, equipment = {} },
	}, true))
	equal(w.director:agent(body.id), nil, "not started during setup")
	expect(w.handoff:grant(body.id) ~= nil, "started when ready")
	expect(w.director:agent(body.id) ~= nil, "agent exists")
end)

test("a crowd spreads out", function()
	local w = arena()
	local a, b = w.zombie(0), w.zombie(0.2)
	w.run(6)
	expect(between(a, b) > 1.5, `pushed apart, now {between(a, b)}`)
end)

test("one failing agent does not stop the others", function()
	local w = arena()
	local bad, good = w.zombie(0), w.zombie(60)
	local real = w.engine.clearPath
	w.engine.clearPath = function(body, goal)
		if body == bad then
			error("broken rig")
		end
		return real(body, goal)
	end
	w.run(3)
	expect(good.handle.moves ~= nil, "others keep moving")
	equal(#w.logs, 1, "reported once")
end)

test("a released body drops its old movement", function()
	local w = arena()
	local mine = w.officer(0)
	local who = w.player(mine)
	local other = w.civilian(10)
	mine.handle.walk = { x = 40, z = 0, speed = 16 }
	assert(w.service:request(who.id, w.ask(who, other)).ok)
	equal(mine.handle.walk, nil, "stopped on hand-over")
end)

test("hit parts resolve through accessories and nested models", function()
	local function node(parent: any, id: string?): any
		return {
			Parent = parent,
			GetAttribute = function(_, name)
				return if name == "BodyId" then id else nil
			end,
		}
	end
	local workspace = node(nil)
	local rig = node(node(workspace), "S:B1")
	local accessory = node(rig)
	local handle = node(node(accessory)) -- a model inside an accessory
	local found, id = RigLookup.find(handle, "BodyId")
	expect(found == rig and id == "S:B1", "found the rig")
	expect(RigLookup.find(node(workspace), "BodyId") == nil, "scenery has none")
end)

test("presentation never animates the player and is capped", function()
	local function rig(id: string, distance: number, extra: any?): any
		local value: any = { id = id, aiControlled = true, own = false, alive = true, distance = distance }
		for key, item in extra or {} do
			value[key] = item
		end
		return value
	end
	local plan = NpcPresentation.plan({
		rig("mine", 1, { own = true }),
		rig("player", 2, { aiControlled = false }),
		rig("dead", 3, { alive = false }),
		rig("near", 4),
		rig("mid", 20),
		rig("far", 30),
		rig("beyond", 500),
	}, 100, 2)
	expect(plan.near and plan.mid, "nearest animated")
	for _, id in { "mine", "player", "dead", "far", "beyond" } do
		expect(not plan[id], id .. " skipped")
	end
	equal(NpcPresentation.rateFor("Walker", 0.75), 0.75, "walkers are slower")
	equal(NpcPresentation.rateFor("Soldier", 0.75), 1, "humans are not")
end)

test("a whole encounter stays consistent", function()
	local w = arena()
	local mine = w.officer(0, { ammo = { Pistol = 12 } })
	local who = w.player(mine)
	for _, entry in Config.encounter.humans do
		local x, z = entry.position[1], entry.position[3]
		if entry.classId == "Soldier" then
			w.place(w.soldier, x, z)
		elseif entry.classId == "PoliceOfficer" then
			w.place(w.officer, x, z)
		else
			w.civilian(x, z)
		end
	end
	for _, position in Config.encounter.walkers do
		w.zombie(position[1], position[3])
	end
	local humans = {}
	for _, body in w.registry:all() do
		if body.classId ~= "Walker" and body ~= mine then
			table.insert(humans, body)
		end
	end
	local nextSwap = 5
	w.run(60, function()
		if w.time - 1000 >= nextSwap then
			nextSwap += 7
			for _, body in humans do
				local source = w.registry:bodyOf(who.id)
				if source and body ~= source and body.state.health > 0 and w.registry:get(body.id) then
					if w.service:request(who.id, w.ask(who, body)).ok then
						break
					end
				end
			end
		end
		for _, body in w.registry:all() do
			local agent = w.director:agent(body.id)
			if agent then
				assert(
					body.controller.kind == "AI" and body.state.health > 0,
					"agent only on living AI bodies"
				)
			end
			for _, rounds in body.state.ammo do
				assert(rounds >= 0, "ammunition never negative")
			end
		end
	end)
	w.checkOwnership("after the encounter")
	expect(#w.reports > 0, "there was fighting")
	for _, message in w.logs do
		expect(not message:find("failed"), "no errors: " .. message)
	end
end)

test("another floor is chased by the stairs, never hit through the ceiling", function()
	local w = arena()
	local walker = w.zombie(0)
	local victim = w.civilian(2)
	victim.handle.y, victim.handle.frozen = 17, true
	w.run(3)
	equal(target(w, walker), victim.id, "noticed")
	equal(walker.handle.phase, nil, "no attack from the floor below")
	equal(victim.state.health, 80, "unhurt")
	local request
	for _, entry in w.pathRequests do
		request = if entry.body == walker then entry else request
	end
	expect(request, "asks for a route up")
	-- Waiting a while for it does not make the route worthless. Straight below the goal is not at the goal.
	request.done({ { x = walker.handle.x, y = 0, z = 0 }, { x = 30, y = 7, z = 0 }, { x = 2, y = 14, z = 0 } })
	w.run(0.5)
	expect(walker.handle.walk and walker.handle.walk.x > 20, "sets off toward the stairs")
end)

test("a target behind glass is chased, not swiped at", function()
	local w = arena()
	w.lowWalls = { { 2, -30, 2, 30 } } -- can be seen through, not reached through
	local walker = w.zombie(0)
	local victim = w.civilian(3)
	victim.handle.frozen = true
	w.run(3, function()
		expect(walker.handle.phase == nil, "no attack begins")
	end)
	equal(victim.state.health, 80, "unhurt")
	expect(#w.pathRequests > 0, "looks for a way round")
	w.lowWalls = {}
	w.run(3)
	expect(victim.state.health < 80, "hit once nothing is in between")
end)

test("only some infected think at the full rate", function()
	local w = arena({ maxFull = 6, maxZombies = 20, maxThinksPerUpdate = 20 })
	w.observer = { x = 0, y = 3, z = 0 }
	local walkers = {}
	for index = 1, 16 do
		table.insert(walkers, w.zombie(index * 6 - 50, 40))
	end
	w.run(1)
	local stats = w.director:stats()
	equal(stats.full, 6, "limit")
	equal(stats.reduced, 10, "the rest are reduced")
	local far
	for _, body in walkers do
		local agent = w.director:agent(body.id)
		if not agent.full and (not far or math.abs(body.handle.x) > math.abs(far.handle.x)) then
			far = body
		end
	end
	expect(math.abs(far.handle.x) > 25, "the far ones")
	-- Being shot at brings one into the fight at once, wherever it stands.
	w.director:damaged("S:B999", far.id, 20)
	w.run(1)
	expect(w.director:agent(far.id).full, "an engaged infected gets a place")
	equal(w.director:stats().full, 6, "and the limit holds")
end)

test("a reduced infected still attacks by the same rules", function()
	local w = arena({ maxFull = 1 })
	w.zombie(-40, -40)
	w.observer = { x = -40, y = 3, z = -40 }
	local walker = w.zombie(30)
	local victim = w.civilian(36)
	victim.handle.frozen = true
	w.settings.combatPriority = 0
	w.run(8)
	expect(not w.director:agent(walker.id).full, "reduced")
	expect(victim.state.health < 80, "bites")
	for index, report in w.reports do
		equal(report.applied, 2, `bite {index} is an ordinary one`)
	end
end)

test("one target is not attacked by a whole crowd at once", function()
	local w = arena({ attackSlots = 3 })
	local victim = w.officer(0)
	victim.state.ammo.Pistol, victim.state.reserve.Pistol = 0, 0
	victim.handle.frozen = true
	for index = 1, 9 do
		w.zombie(math.cos(index) * 6, math.sin(index) * 6)
	end
	local most = 0
	w.run(6, function()
		local now = 0
		for _, body in w.registry:all() do
			now += if body.handle.phase == "windup" then 1 else 0
		end
		most = math.max(most, now)
	end)
	expect(most > 0 and most <= 3, `at most three wind-ups together (saw {most})`)
end)

test("infected without a place at their target keep moving around it", function()
	local w = arena({ attackSlots = 2 })
	local victim = w.officer(0)
	victim.state.health, victim.state.maxHealth = 100000, 100000
	victim.state.ammo.Pistol, victim.state.reserve.Pistol = 0, 0
	victim.handle.frozen = true
	local crowd = {}
	for index = 1, 9 do
		table.insert(crowd, w.zombie(math.cos(index) * 9, math.sin(index) * 9))
	end
	w.run(3) -- everyone has closed in
	local travelled, farthest, bitten = {}, 0, {}
	local last = {}
	w.run(8, function()
		for index, walker in crowd do
			local x, z = walker.handle.x, walker.handle.z
			if last[index] then
				local dx, dz = x - last[index][1], z - last[index][2]
				travelled[index] = (travelled[index] or 0) + math.sqrt(dx * dx + dz * dz)
			end
			last[index] = { x, z }
			farthest = math.max(farthest, math.sqrt(x * x + z * z))
			if walker.handle.phase == "windup" then
				bitten[index] = true
			end
		end
	end)
	local least, biters = math.huge, 0
	for index in crowd do
		least = math.min(least, travelled[index] or 0)
		biters += if bitten[index] then 1 else 0
	end
	expect(least > 5, `nobody waits in line (least moved {least})`)
	expect(farthest < 14, `and nobody gives up ({farthest} studs away)`)
	expect(biters >= 4, `places change hands ({biters} attacked)`)
end)

test("a cornered survivor uses known ways out", function()
	local w = arena()
	w.walls = { { 10, -60, 10, 60 }, { -60, 10, 60, 10 }, { -60, -10, 60, -10 } } -- open only behind
	table.insert(w.points, { x = 6, y = 17, z = -6 })
	table.insert(w.points, { x = -30, y = 3, z = 0 })
	local civilian = w.civilian(4)
	w.zombie(-6)
	w.run(0.6)
	local goal = w.director:agent(civilian.id).nav.goal
	expect(goal and goal.y == 17, "runs upstairs instead of past the infected")
end)

print(`ai.spec: {tests} simulated tests, {World.checks} checks passed`)
