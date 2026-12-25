-- Runs the real server scripts on the authored city: population, readiness, restarts and the
-- developer stress presets. Rigs walk through walls here, and nothing shows how many
-- infected Roblox or a phone can handle.
local ServerRig = require("./ServerRig")

local Config = ServerRig.Config
local expect, equal, start, test = ServerRig.expect, ServerRig.equal, ServerRig.start, ServerRig.test

local function city(options: any, extra: any?): any
	local all: any = { deferred = options.deferred, urban = true }
	for key, value in extra or {} do
		all[key] = value
	end
	return start(all)
end
local LIMITS = Config.urban.ai

test("the city is inhabited, and waits for its player", function(options)
	local rig = city(options, { silent = true })
	local e = rig.e
	rig.run(6)
	local session = rig.session()
	local counts = session.population:counts()
	equal(session:phaseOf(rig.player), "Active", "embodied")
	expect(counts.total >= 40 and counts.total <= 60, `{counts.total} infected`)
	equal(counts.active, LIMITS.maxZombies, "rig budget filled")
	equal(counts.dead, 0, "all alive")
	expect(not session.ai:isEnabled(), "nobody hunts a client that has not loaded")
	local places = {}
	for _, body in session.registry:all() do
		places[body] = body.handle.HumanoidRootPart.Position
	end
	rig.run(4)
	for body, place in places do
		expect(body.handle.HumanoidRootPart.Position == place, "and nobody moves")
	end
	rig.run(Config.run.clientWait)
	expect(not session.ai:isEnabled(), "however long it takes to load")
	equal(session.mission.state, "Waiting", "nor does the clock run")
	rig.wake()
	rig.run(1)
	expect(session.ai:isEnabled() and session.mission.state == "Running", "begins once the client is ready")
	expect(session.mission:elapsed() < 1.1, "from the full time")
	rig.clean("loaded client")

	local blind = city(options, { blind = true })
	blind.run(Config.run.clientWait - 2)
	equal(blind.session().mission.state, "Waiting", "a client that does not see its host yet")
	blind.run(4)
	equal(blind.session().mission.state, "Running", "but a lost rig cannot block the run for ever")
	e.shutdown()
end)

test("budgets hold while the city fights", function(options)
	local rig = city(options)
	local e = rig.e
	rig.run(3)
	local session = rig.session()
	local identity = {}
	for _, record in session.population:records() do
		expect(not identity[record.id], "unique record")
		identity[record.id] = record.appearanceId
	end
	local killed = 0
	for step = 1, 60 do
		rig.run(0.5)
		local counts, ai = session.population:counts(), session.ai:stats()
		assert(counts.active + counts.starting <= LIMITS.maxZombies, "rig limit")
		assert(ai.full <= LIMITS.maxFull, "full simulation limit")
		assert(ai.paths <= Config.ai.maxConcurrentPaths, "path limit")
		assert(ai.corpses <= Config.ai.maxCorpses + 3, "corpse limit")
		assert(
			#e.workspace.Hosts:GetChildren() <= LIMITS.maxZombies + Config.ai.maxHumans + 13,
			"rigs in all"
		)
		if step % 2 == 0 and killed < 24 then
			for _, body in session.registry:all() do
				if body.classId == "Walker" and body.state.health > 0 then
					body.handle:FindFirstChildOfClass("Humanoid").Health = 0
					killed += 1
					break
				end
			end
		end
	end
	rig.run(2)
	local counts = session.population:counts()
	expect(counts.dead >= killed, `{killed} killed, {counts.dead} recorded`)
	equal(counts.total, counts.dead + counts.active + counts.dormant + counts.starting, "none lost or added")
	expect(counts.active <= counts.total - killed, "and none replaced")
	for _, record in session.population:records() do
		equal(identity[record.id], record.appearanceId, "same look throughout")
		local body = record.bodyId and session.registry:get(record.bodyId)
		if body then
			equal(body.handle:GetAttribute("AppearanceId"), record.appearanceId, "rig wears it")
		end
	end
	rig.clean("city fight")
end)

test("a restart keeps the city and replaces everyone in it", function(options)
	local rig = city(options)
	local e = rig.e
	rig.run(4)
	local map = e.workspace.UrbanMap
	local size = #map:GetDescendants()
	local before = e.census()
	local requested = e.rigsRequested
	local previous = {}
	for cycle = 1, 5 do
		local old = rig.session()
		for _, record in old.population:records() do
			previous[record] = true
		end
		for _, body in old.registry:all() do
			if body.classId == "Walker" and body.state.health > 0 then
				body.handle:FindFirstChildOfClass("Humanoid").Health = 0
			end
		end
		rig.run(1)
		expect(old.population:counts().dead > 0, "some are dead")
		rig.fail()
		if cycle % 2 == 0 then
			e.rigDelay = 1.5
		end
		rig.client:restart()
		rig.run(6)
		local session = rig.session()
		expect(session ~= old, "a new session")
		equal(rig.phase(), "Active", "playing")
		equal(old.population:update(), 0, "the old population is over")
		local counts = session.population:counts()
		equal(counts.dead, 0, "nobody is dead at the start")
		equal(counts.active, LIMITS.maxZombies, "the same number of rigs")
		for _, record in session.population:records() do
			expect(not previous[record] and record.id:find(session.id, 1, true) == 1, "new records")
		end
		expect(e.workspace.UrbanMap == map, "the same map")
		equal(#map:GetDescendants(), size, "nothing added to it or taken from it")
	end
	equal(e.rigsRequested, requested, "looks are built once, then copied")
	local after = e.census()
	for _, key in { "folders", "rigs", "handlers", "connections" } do
		equal(after[key], before[key], `after restarts: {key}`)
	end
	rig.clean("city restarts")
end)

test("a body keeps its look and weapon when it changes hands", function(options)
	local rig = city(options)
	rig.run(3)
	local first = rig.player.Character
	equal(first:GetAttribute("AppearanceId"), "POLICE_PATROL_A", "the starting officer")
	local weapon = first.HostWeapon
	local muzzle = weapon:GetChildren()[1].Muzzle
	expect(muzzle and muzzle.ClassName == "Attachment", "muzzle contract")
	for _, part in weapon:GetChildren() do
		expect(
			part.CanCollide == false and part.CanQuery == false and part.Massless,
			"weapon parts are inert"
		)
		equal(part.Weld.Part0, first.RightHand, "held by this body's own hand")
	end
	for _, part in first.Outfit:GetChildren() do
		expect(
			part.CanCollide == false and part.CanQuery == false and part.Massless,
			"outfit parts are inert"
		)
		equal(part.Weld.Part0.Parent, first, "worn by this body")
	end
	local looks = {}
	for _, body in rig.session().registry:all() do
		looks[body.handle] = body.handle:GetAttribute("AppearanceId")
	end
	rig.kill()
	rig.run(0.2)
	local targets = {}
	for id in rig.client.state.targeting.targets do
		table.insert(targets, id)
	end
	expect(#targets > 0, "a host can be reached from the start")
	rig.client:setCandidates(targets)
	rig.client:press()
	rig.e.drain()
	local second = rig.player.Character
	expect(second and second ~= first, "moved")
	equal(second:GetAttribute("AppearanceId"), looks[second], "same look")
	local shown = second:FindFirstChild("HostWeapon")
	equal(shown ~= nil, second.Name ~= "Civilian", "same equipment")
	rig.clean("possession")
end)

test("stress presets exist only for developers and respect their mode", function(options)
	local rig = city(options, { devTest = true })
	local e = rig.e
	rig.run(3)
	local function command(name: string)
		e.remotes.Parent.LastHostDevTest:FireServer(rig.player, name)
		e.drain()
	end
	local session = rig.session()
	expect(session.population ~= nil, "without fixtures the encounter runs")
	command("StressPreset") -- 24
	command("StressStart")
	rig.run(4)
	equal(session.population:counts().total, 24, "24 records")
	expect(session.population:counts().active >= 20, "with rigs for all but the farthest")
	for _ = 1, 4 do
		command("StressPreset") -- 100
	end
	command("StressStart")
	rig.run(5)
	local counts = session.population:counts()
	equal(counts.total, 100, "100 records")
	equal(counts.active, LIMITS.maxZombies, "ordinary limits still apply")
	command("StressMode") -- a rig each
	command("StressStart")
	rig.run(8)
	counts = session.population:counts()
	equal(counts.active, 100, "explicitly allowed to have 100 rigs")
	expect(session.ai:stats().full <= LIMITS.maxFull, "but not 100 full minds")
	command("StressMode") -- all active
	command("StressStart")
	rig.run(8)
	equal(session.ai:stats().full, 100, "all of them, when asked for")
	expect(e.census().rigs <= 101, "the earlier presets are gone")

	command("Encounter")
	rig.run(5)
	expect(session.population:counts().active <= LIMITS.maxZombies, "limits are back")
	expect(session.ai:stats().full <= LIMITS.maxFull, "both of them")
	local plain = city(options)
	equal(plain.e.remotes.Parent:FindFirstChild("LastHostDevTest"), nil, "absent from the game")
	rig.clean("stress")
end)

ServerRig.summary("city.spec")
