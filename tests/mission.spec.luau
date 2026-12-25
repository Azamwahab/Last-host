-- Simulated tests of the objective, the movement guard and the movement of infected without
-- a rig. Time, sight and walls are doubles. Not evidence of behavior inside Roblox.
local Config = require("../src/shared/Config")
local Migration = require("../src/server/Core/Migration")
local Mission = require("../src/server/Core/Mission")
local MovementGuard = require("../src/server/Core/MovementGuard")
local Streets = require("../src/server/Core/Streets")
local World = require("./World")

local expect, equal = World.expect, World.equal
local tests = 0
local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local DURATION, WINDOW = Config.mission.duration, Config.possession.emergencyWindow

-- A mission over the real PossessionService, updated in the order GameSession uses.
local function run(infected: any?): any
	local w = World.new()
	local r: any = { w = w, ended = {}, infected = infected or { total = 5, left = 5 } }
	r.host = w.officer(0)
	r.who = w.player(r.host)
	r.friend = w.body(3)
	r.mission = Mission.new({
		duration = DURATION,
		now = function()
			return w.time
		end,
		standing = function()
			return w.service:standing()
		end,
		infected = function()
			return r.infected
		end,
		ended = function(state, cause)
			table.insert(r.ended, `{state} {cause}`)
			if state == "Completed" then
				w.service:completeAll(cause)
			end
		end,
	})
	function r.update()
		w.service:update()
		r.mission:update()
	end
	function r.begin()
		r.mission:start()
		w.stats:missionStarted()
		r.update()
	end
	function r.count(kind: string): number
		local total = 0
		for _, event in w.events do
			total += if event.type == kind then 1 else 0
		end
		return total
	end
	return r
end

test("the clock runs only from the start, and only once", function()
	local r = run()
	r.w.wait(DURATION * 2)
	r.update()
	equal(r.mission.state, "Waiting", "waiting costs no time")
	equal(r.mission:summary().remaining, DURATION, "full time left")
	expect(r.mission:start() and not r.mission:start(), "started once")
	r.w.stats:missionStarted()
	r.w.wait(DURATION - 1)
	r.update()
	equal(r.mission.state, "Running", "not a second early")
	equal(r.mission:summary().remaining, 1, "remaining")
	r.w.wait(1)
	r.update()
	r.w.wait(60)
	r.update()
	equal(table.concat(r.ended, ","), "Completed Survived", "completed once")
	equal(r.count("RunCompleted"), 1, "announced once")
	local result = r.who.result
	equal(result.survivedSeconds, DURATION, "waiting before the start is not counted")
	equal(result.survivors, 2, "the player's host and the friend")
	expect(r.host.controller.kind == "AI" and r.w.character[r.who.id] == nil, "the host is let go")
	equal(r.w.service:request(r.who.id, r.w.ask(r.who, r.friend)).code, "RunOver", "no possession after")
	r.w.service:fail(r.who.id, "StartFailed")
	r.w.service:bodyLost(r.host.id, "Dead")
	equal(r.who.phase, "Completed", "a completed run cannot fail")
	equal(r.count("RunFailed") + r.count("EmergencyStarted"), 0, "nor start a rescue")
end)

test("every infected defeated ends it early", function()
	local r = run({ total = 5, left = 1 })
	r.begin()
	r.w.wait(20)
	r.update()
	equal(r.mission.state, "Running", "one left, with or without a rig")
	r.infected.left = 0
	r.update()
	equal(r.ended[1], "Completed AllDefeated", "early")
	equal(r.who.result.survivedSeconds, 20, "real duration")
	local empty = run({ total = 0, left = 0 })
	empty.begin()
	equal(empty.mission.state, "Running", "an empty city is not a victory")
end)

test("a rescue has to succeed before anything is awarded", function()
	-- Dies just before the end; time runs out during the rescue, which succeeds.
	local r = run()
	r.begin()
	r.w.wait(DURATION - 1)
	r.w.vitals:damage(r.host.id, 1000)
	r.update()
	r.w.wait(1.5)
	r.update()
	expect(r.who.phase == "Emergency" and r.mission.state == "Running", "time is up, but nothing is won")
	equal(r.mission:summary().remaining, 0, "clock at zero")
	r.w.service:request(r.who.id, r.w.askRescue(r.who, r.friend))
	equal(r.who.phase, "Active", "rescued")
	r.update()
	equal(r.mission.state, "Completed", "then completed")
	equal(r.who.result.rescues, 1, "with its rescue")
	equal(r.who.result.possessions, 0, "which is not an ordinary possession")

	-- The same, without a rescue. The last infected dying meanwhile does not help either.
	r = run()
	r.begin()
	r.w.wait(DURATION - 1)
	r.w.vitals:damage(r.host.id, 1000)
	r.infected.left = 0
	r.w.wait(WINDOW - 0.1)
	r.update()
	equal(r.mission.state, "Running", "still open")
	r.w.wait(0.2)
	r.update()
	equal(r.who.phase, "Failed", "lost")
	equal(table.concat(r.ended, ","), "Failed NobodyLeft", "and the mission with it")
	equal(r.count("RunCompleted"), 0, "never completed")
end)

test("death and the deadline in the same step", function()
	-- Whichever signal comes first, a dead host is never completed.
	local r = run()
	r.begin()
	r.w.wait(DURATION)
	r.w.vitals:damage(r.host.id, 1000)
	r.update()
	equal(r.who.phase, "Emergency", "death reported before the update")

	r = run()
	r.begin()
	r.w.wait(DURATION)
	r.host.handle.ready = false -- dead in the engine, not yet reported
	r.update()
	equal(r.mission.state, "Running", "an unreported death is waited for")
	r.host.handle.ready = true
	r.w.vitals:damage(r.host.id, 1000)
	r.update()
	equal(r.who.phase, "Emergency", "then it is a rescue")

	-- A rescue and its deadline in the same step: expiry is settled first.
	r.w.wait(WINDOW + 0.01)
	r.update()
	equal(r.mission.state, "Failed", "expired")
	local answer = r.w.service:request(r.who.id, r.w.ask(r.who, r.friend, { emergencyId = "S:E1" }))
	expect(not answer.ok, "too late")
	equal(r.count("RunFailed"), 1, "one result")
end)

test("someone who has failed stays failed when others complete", function()
	local r = run()
	local second = r.w.officer(40)
	local other = r.w.player(second)
	r.begin()
	r.w.service:fail(other.id, "LinkLost")
	r.update()
	equal(r.mission.state, "Running", "the other one is alive")
	r.w.wait(DURATION)
	r.update()
	expect(other.phase == "Failed" and r.who.phase == "Completed", "each has their own result")
	equal(r.count("RunFailed"), 1, "one failure")
	equal(r.count("RunCompleted"), 1, "one completion")
end)

test("ready is only for this session and a host that exists", function()
	local r = run()
	local service = r.w.service
	service:query(r.who.id, { kind = "Ready", queryId = 1, sessionId = "Old" })
	expect(not service:isReady(r.who.id), "an old session's report")
	r.w.wait(1)
	service:query(r.who.id, { kind = "Ready", queryId = 2 })
	expect(not service:isReady(r.who.id), "no session")
	r.w.wait(1)
	service:query(r.who.id, { kind = "Ready", queryId = 3, sessionId = "S" })
	expect(service:isReady(r.who.id), "reported")
	local late = service:addConsciousness(1)
	service:query(late.id, { kind = "Ready", queryId = 1, sessionId = "S" })
	expect(not service:isReady(late.id), "nothing to see without a host")
end)

test("movement guard", function()
	local settings = Config.movement
	local guard = MovementGuard.new(settings)
	local function at(x: number, y: number?): any
		return { x = x, y = y or 3, z = 0 }
	end
	guard:trust("B", at(0), 0)
	local x, now = 0, 0
	for _ = 1, 100 do
		x += 1.6
		now += 0.1
		assert(guard:observe("B", at(x), now), "FAILED: walking is believed")
	end
	expect(guard:observe("B", at(x + 16), now + 1), "one second of silence, then a burst")
	x, now = x + 16, now + 1
	expect(guard:observe("B", at(x, 3 - 25), now + 0.3), "a fall")
	expect(guard:observe("B", at(x, 3), now + 2), "and stairs back up")
	now += 2
	expect(not guard:observe("B", at(x + 100), now + 0.1), "a teleport")
	equal((guard:lastValid("B") :: any).x, x, "the last believed place is kept")
	expect(not guard:isVerified("B"), "and the claim is marked")
	expect(not guard:observe("B", at(x, 60), now + 0.2), "flying up")
	expect(not guard:observe("B", at(0 / 0), now + 0.2), "not a number")
	expect(not guard:observe("B", at(x + 100), now + 2), "waiting a little is not enough")
	expect(guard:observe("B", at(x + 100), now + 4), "an honest client recovers by itself")
	guard:forget("B")
	equal(guard:lastValid("B"), nil, "forgotten")
	expect(guard:observe("B", at(900), now + 5), "a new owner starts afresh")

	local w = World.new()
	local host, friend = w.officer(0), w.body(3)
	local who = w.player(host)
	host.handle.doubted = true
	equal(w.service:request(who.id, w.ask(who, friend)).code, "PositionUnverified", "no possession")
	host.handle.doubted = false
	w.wait(Config.possession.cooldown + 1)
	expect(w.service:request(who.id, w.ask(who, friend)).ok, "until it is believed again")
end)

-- A cross of streets: A - B - C along x, D north of B, and E alone.
local function streets(): any
	local function node(name: string, x: number, z: number, links: { string }): any
		return { name = name, position = { x = x, y = 3, z = z }, links = links }
	end
	return Streets.new({
		node("A", -100, 0, { "B" }),
		node("B", 0, 0, { "C", "D" }),
		node("C", 100, 0, {}),
		node("D", 0, -40, {}),
		node("E", 500, 500, {}),
	})
end

test("streets", function()
	local map = streets()
	equal(map:step(1, 3), 2, "from A to C over B")
	equal(map:step(2, 3), 3, "then C")
	equal(map:step(3, 3), nil, "there")
	equal(map:step(3, 1), 2, "links work both ways")
	equal(map:step(1, 5), nil, "no way")
	equal(map:distance(1, 4), 140, "length")
	equal(map:near({ x = 10, y = 3, z = 0 }, 60, 1)[1], 2, "nearest")
	equal(#map:near({ x = 10, y = 17, z = 0 }, 60, 1), 0, "not from another floor")
	expect(
		not pcall(Streets.new, { { name = "A", position = { x = 0, y = 0, z = 0 }, links = { "Z" } } }),
		"a broken map is refused"
	)
end)

local function crowd(places: { any }): any
	local c: any = { time = 0, noise = {}, players = {}, visible = false, walls = false, records = {} }
	for index, place in places do
		table.insert(c.records, {
			id = `Z{index}`,
			appearanceId = `LOOK_{index}`,
			position = { x = place[1], y = place[3] or 3, z = place[2] },
			facing = 0,
			health = 40 + index,
			tier = "Dormant",
			credit = { index },
		})
	end
	c.checks = 0
	c.migration = Migration.new({
		settings = Config.migration,
		streets = streets(),
		now = function()
			return c.time
		end,
		disturbances = function()
			return c.noise
		end,
		players = function()
			return c.players
		end,
		isVisible = function(point)
			return if type(c.visible) == "function" then c.visible(point) else c.visible
		end,
		canWalk = function()
			c.checks += 1
			return not c.walls
		end,
	})
	function c.run(seconds: number)
		for _ = 1, seconds / Config.population.updateInterval do
			c.time += Config.population.updateInterval
			local before = {}
			for index, record in c.records do
				before[index] = record.position
			end
			c.moved = c.migration:update(c.records)
			expect(c.moved <= Config.migration.maxMoves, "within budget")
			for index, record in c.records do
				local dx = record.position.x - before[index].x
				local dz = record.position.z - before[index].z
				local limit = Config.migration.speed * Config.population.updateInterval + 1e-6
				assert(math.sqrt(dx * dx + dz * dz) <= limit, "FAILED: nobody jumps")
			end
		end
	end
	return c
end

test("infected without a rig walk to gunfire, and nothing else about them changes", function()
	local c = crowd({ { -100, 12 }, { -100, 12, 17 }, { 0, -40 } })
	local start = c.records[1].position
	c.run(5)
	equal(c.records[1].position, start, "quiet: nobody moves")
	c.noise = { { x = 60, y = 3, z = 5 } }
	c.run(1)
	c.noise = {}
	c.run(10)
	local walker = c.records[1]
	expect(walker.position.x > -60 and walker.position.z == 0, "on the street, on its way")
	expect(walker.approaching, "marked")
	expect(math.abs(walker.facing - -90) < 1, `facing its way ({walker.facing})`)
	equal(c.records[2].position.y, 17, "upstairs it stays")
	equal(c.records[2].position.x, -100, "where it was")
	expect(walker.id == "Z1" and walker.appearanceId == "LOOK_1" and walker.health == 41, "same infected")
	expect(walker.tier == "Dormant" and walker.credit[1] == 1, "same state")
	c.run(Config.migration.attentionSeconds)
	local rest = walker.position
	c.run(3)
	equal(walker.position, rest, "it loses interest")
	expect(not walker.approaching, "and its mark")
	-- With a rig it walks by itself, so the old way is forgotten.
	walker.tier = "Active"
	walker.position = { x = -80, y = 3, z = 30 }
	c.noise = { { x = 60, y = 3, z = 5 } }
	c.run(1)
	equal(walker.position.x, -80, "a rig is never moved")
	walker.tier = "Dormant"
	c.walls = true
	c.run(3)
	equal(walker.position.x, -80, "walled in, it does not reach the street")
	walker.tier = "Dead"
	c.walls = false
	c.run(40)
	equal(walker.position.x, -80, "the dead stay")
end)

test("they keep out of sight, away from players and out of each other", function()
	local c = crowd({ { -100, 0 }, { -96, 0 }, { -92, 0 }, { -88, 0 } })
	c.players = { { x = 100, y = 3, z = 0 } }
	c.visible = function(point)
		return point.x > -50
	end
	c.noise = { { x = 100, y = 3, z = 0 } }
	c.run(30)
	for index, record in c.records do
		expect(record.position.x <= -50, `{index} stops before it would be seen`)
		for other = index + 1, #c.records do
			local gap = math.abs(record.position.x - c.records[other].position.x)
			expect(gap >= Config.migration.spacing * 0.5, `{index} and {other} are apart ({gap})`)
		end
	end
	c.visible = false
	c.run(60)
	for index, record in c.records do
		expect(
			record.position.x <= 100 - Config.migration.standoff,
			`{index} keeps its distance ({record.position.x})`
		)
	end
	local far = crowd({ { -100, 12 } })
	far.walls = true
	far.noise = { { x = 0, y = 3, z = 0 } }
	far.run(20)
	expect(far.checks <= 3, `a way out is not searched for all the time ({far.checks})`)
end)

print(`mission.spec: {tests} simulated tests, {World.checks} checks passed`)
