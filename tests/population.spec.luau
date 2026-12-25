-- Simulated tests of the infected population records. Rigs, players and sight are doubles;
-- the numbers are configured limits, not capacity measured in Roblox.
local Config = require("../src/shared/Config")
local Population = require("../src/server/Core/Population")
local RunStats = require("../src/server/Core/RunStats")
local Tiers = require("../src/server/Core/AI/Tiers")

local tests, checks = 0, 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end
local function equal(actual: any, expected: any, label: string)
	expect(actual == expected, `{label} (expected {expected}, got {actual})`)
end
local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local settings = Config.population

-- Infected on a line, `gap` studs apart, watched from x = 0.
local function world(count: number, gap: number, maxRigs: number): any
	local w: any = {
		time = 100,
		bodies = {},
		nextBody = 0,
		focus = { { x = 0, y = 3, z = 0 } },
		visible = {}, -- record id -> true
		occupied = {}, -- record id -> somebody stands on its place
		busy = {}, -- body id -> true
		pending = {}, -- rigs being made, when w.slow
		released = {},
		slow = false,
		logs = {},
	}
	local spawns = {}
	for index = 1, count do
		table.insert(spawns, {
			position = { x = index * gap, y = 3, z = 0 },
			facing = index,
			appearanceId = `LOOK_{index}`,
			group = "Street",
		})
	end
	local function byPosition(point: any): any
		for _, record in w.population:records() do
			if record.position == point then
				return record
			end
		end
		return nil
	end
	function w.finish(record: any): boolean
		w.nextBody += 1
		local id = `B{w.nextBody}`
		w.bodies[id] = {
			position = record.position,
			facing = record.facing,
			health = record.health or 100,
			appearanceId = record.appearanceId,
		}
		local wanted = w.population:created(record, id)
		if not wanted then
			w.bodies[id] = nil
		end
		return wanted
	end
	w.population = Population.new({
		sessionId = "S",
		settings = settings,
		maxRigs = function()
			return maxRigs
		end,
		now = function()
			return w.time
		end,
		focus = function()
			return w.focus
		end,
		isVisible = function(point)
			local record = byPosition(point)
			return record ~= nil and w.visible[record.id] == true
		end,
		isClear = function(point)
			local record = byPosition(point)
			return not (record and w.occupied[record.id])
		end,
		isBusy = function(bodyId)
			return w.busy[bodyId] == true
		end,
		read = function(bodyId)
			return w.bodies[bodyId]
		end,
		create = function(record)
			if w.fails then
				w.population:created(record, nil)
			elseif w.slow then
				table.insert(w.pending, record)
			else
				w.finish(record)
			end
		end,
		release = function(record)
			table.insert(w.released, record.id)
			w.bodies[record.bodyId] = nil
		end,
		log = function(message)
			table.insert(w.logs, message)
		end,
	}, spawns)
	function w.load()
		repeat
			local started = w.population:update(true)
		until started == 0
	end
	function w.run(updates: number)
		for _ = 1, updates do
			w.time += settings.updateInterval
			w.population:update()
			local live = 0
			for _, body in w.bodies do
				live += if body.health > 0 then 1 else 0
			end
			expect(live <= maxRigs, "never more rigs than allowed")
		end
	end
	function w.record(index: number): any
		return w.population:records()[index]
	end
	return w
end

test("only the nearest records hold rigs", function()
	local w = world(56, 2, 40)
	equal(w.population:update(true), settings.maxActivationsPerUpdate, "a few per step")
	w.load()
	local counts = w.population:counts()
	equal(counts.total, 56, "everyone is recorded")
	equal(counts.active, 40, "budget filled")
	equal(counts.dormant, 16, "the rest wait")
	for index = 1, 56 do
		equal(w.record(index).tier, if index <= 40 then "Active" else "Dormant", `record {index}`)
		equal(w.record(index).id, `S:Z{index}`, "belongs to the session")
	end
	w.run(40)
	equal(#w.released, 0, "nobody is swapped for a slightly nearer one")

	local small = world(10, 60, 40)
	small.load()
	equal(small.population:counts().active, 2, "nobody beyond the activation distance")
end)

test("identity, health and place survive losing and regaining a rig", function()
	local w = world(3, 20, 10)
	w.load()
	local record = w.record(2)
	local body = w.bodies[record.bodyId]
	body.position, body.health, body.facing = { x = 45, y = 17, z = 9 }, 35, 90
	w.run(1)
	equal(record.health, 35, "damage recorded")

	w.focus = { { x = 400, y = 3, z = 0 } }
	w.run(30)
	equal(w.population:counts().active, 0, "all far away: no rigs")
	equal(record.tier, "Dormant", "waiting")
	equal(record.position.y, 17, "where it was")
	local id = record.id

	w.focus = { { x = 45, y = 3, z = 0 } }
	w.run(4)
	equal(record.tier, "Active", "back")
	local again = w.bodies[record.bodyId]
	expect(again ~= body, "a new rig")
	equal(record.id, id, "same infected")
	equal(again.health, 35, "still hurt")
	equal(again.facing, 90, "same facing")
	equal(again.appearanceId, "LOOK_2", "same look")
	equal(again.position.x, 45, "same place")
end)

test("the dead stay dead and nobody replaces them", function()
	local w = world(12, 5, 8)
	w.load()
	for index = 1, 3 do
		w.bodies[w.record(index).bodyId].health = 0
	end
	-- One rig leaves the world some other way, for example by falling out of the map.
	w.bodies[w.record(4).bodyId] = nil
	w.run(20)
	local counts = w.population:counts()
	equal(counts.dead, 4, "four are gone")
	equal(counts.active, 8, "waiting ones move up")
	equal(counts.total, 12, "no new records")
	w.focus = { { x = 900, y = 3, z = 0 } }
	w.run(40)
	w.focus = { { x = 0, y = 3, z = 0 } }
	w.run(20)
	equal(w.population:counts().dead, 4, "and none came back")
	for _, body in w.bodies do
		body.health = 0
	end
	w.run(20)
	counts = w.population:counts()
	expect(counts.dead == 12 and counts.active == 0 and counts.dormant == 0, "the area stays cleared")
end)

test("an infected in view or in a fight keeps its rig", function()
	local w = world(4, 10, 10)
	w.load()
	w.visible["S:Z1"] = true
	w.busy[w.record(2).bodyId] = true
	w.focus = { { x = 500, y = 3, z = 0 } }
	w.run(40)
	equal(w.record(1).tier, "Active", "seen by a player")
	equal(w.record(2).tier, "Active", "fighting")
	equal(w.record(3).tier, "Dormant", "free to go")
	w.visible["S:Z1"], w.busy = nil, {}
	w.run(4)
	equal(w.population:counts().active, 0, "released once nobody notices")
end)

test("nothing appears in front of a player", function()
	local w = world(3, 10, 10)
	w.visible["S:Z2"] = true
	w.run(4)
	equal(w.record(1).tier, "Active", "out of sight")
	equal(w.record(2).tier, "Dormant", "would have popped into view")
	w.visible["S:Z2"] = nil
	w.run(1)
	equal(w.record(2).tier, "Active", "appears unseen")
end)

test("no flicker at the edges", function()
	local w = world(1, settings.activateDistance - 5, 10)
	w.run(1)
	local record = w.record(1)
	equal(record.tier, "Active", "inside")
	for step = 1, 40 do
		w.focus = { { x = if step % 2 == 0 then -10 else 0, y = 3, z = 0 } }
		w.run(1)
	end
	equal(#w.released, 0, "walking back and forth changes nothing")
end)

test("a nearer group takes the place of a far one", function()
	local w = world(20, 7, 5)
	w.load()
	w.focus = { { x = 140, y = 3, z = 0 } } -- at the other end
	w.run(40)
	for index = 16, 20 do
		equal(w.record(index).tier, "Active", `record {index} is near now`)
	end
	equal(w.population:counts().active, 5, "same budget")
end)

test("gunfire wakes the ones around it", function()
	local w = world(1, 200, 5)
	w.run(3)
	equal(w.record(1).tier, "Dormant", "far from the player")
	table.insert(w.focus, { x = 190, y = 3, z = 0 })
	w.run(1)
	equal(w.record(1).tier, "Active", "near a shot")
end)

test("rigs that fail or arrive late", function()
	local w = world(2, 10, 5)
	w.fails = true
	w.run(1)
	equal(w.population:counts().dormant, 2, "back to waiting")
	local attempts = #w.logs
	w.run(3)
	equal(#w.logs, attempts, "not retried at once")
	w.fails = false
	w.run(20)
	equal(w.population:counts().active, 2, "tried again later")

	local late = world(3, 10, 5)
	late.slow = true
	late.run(2)
	equal(late.population:counts().starting, 3, "counted while on the way")
	expect(late.finish(late.pending[1]), "wanted")
	expect(not late.population:created(late.pending[1], "B99"), "a second answer is refused")
	late.population:close()
	expect(not late.finish(late.pending[2]), "refused after the session ended")
	equal(late.population:update(), 0, "and nothing starts any more")
end)

test("damage credit moves with an infected", function()
	local bodies: any = {
		player = { controller = { kind = "Player", consciousnessId = "C1" }, classId = "Soldier" },
		first = {
			id = "first",
			controller = { kind = "AI" },
			classId = "Walker",
			state = { maxHealth = 100 },
		},
		second = {
			id = "second",
			controller = { kind = "AI" },
			classId = "Walker",
			state = { maxHealth = 100 },
		},
	}
	local stats = RunStats.new({
		survivors = function()
			return 0
		end,
		registry = {
			get = function(_, id)
				return bodies[id]
			end,
		} :: any,
		factionOf = function(classId)
			return Config.hostClasses[classId].faction
		end,
		contributionShare = 0.25,
		now = function()
			return 0
		end,
	})
	stats:damaged({ attackerId = "player", targetId = "first", applied = 60, killed = false })
	local credit = stats:takeCredit("first")
	stats:forgetBody("first")
	stats:giveCredit("second", credit)
	stats:damaged({ attackerId = "ai", targetId = "second", applied = 40, killed = true })
	equal(stats:settle("C1").infectedDefeated, 1, "counts although the rig changed")
end)

test("limited places go to the nearest, with a margin", function()
	local function entry(id: string, value: number, holds: boolean): any
		return { id = id, value = value, holds = holds }
	end
	local chosen = Tiers.choose({ entry("a", 10, false), entry("b", 20, true), entry("c", 30, false) }, 1, 15)
	expect(chosen.b and not chosen.a, "ten studs nearer is not enough")
	chosen = Tiers.choose({ entry("a", 1, false), entry("b", 20, true) }, 1, 15)
	expect(chosen.a and not chosen.b, "nineteen studs nearer is")
	equal(next(Tiers.choose({}, 5, 1)), nil, "nobody to choose")
end)

test("nobody appears on top of somebody, and those on their way go first", function()
	local w = world(3, 40, 1)
	w.occupied["S:Z1"] = true
	w.run(1)
	equal(w.record(1).tier, "Dormant", "its place is taken")
	equal(w.record(2).tier, "Active", "the next one is used")

	w = world(2, 40, 1)
	w.record(2).position = { x = 60, y = 3, z = 0 }
	w.record(2).approaching = true -- 20 studs farther, but walking to the fight
	w.run(1)
	equal(w.record(2).tier, "Active", "the approaching one gets the rig")
end)

print(`population.spec: {tests} simulated tests, {checks} checks passed`)
