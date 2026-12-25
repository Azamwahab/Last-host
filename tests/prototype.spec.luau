-- The whole prototype run on the real server scripts and the real client logic: survive,
-- win early, lose, and start again. Rigs and time are doubles; nothing here shows how it
-- plays in Roblox.
local ServerRig = require("./ServerRig")

local Config = ServerRig.Config
local expect, equal, start, test = ServerRig.expect, ServerRig.equal, ServerRig.start, ServerRig.test
local DURATION = Config.mission.duration

local function city(options: any): any
	local rig = start({ deferred = options.deferred, urban = true })
	rig.run(3)
	equal(rig.session().mission.state, "Running", "the mission runs")
	return rig
end

-- Nobody can hurt the player meanwhile, so only the clock matters.
local function protect(rig: any)
	local session = rig.session()
	session.ai:setEnabled(false)
end

test("surviving the time completes the run, and a restart is clean", function(options)
	local rig = city(options)
	local client = rig.client
	protect(rig)
	local shown = client:missionRemaining()
	expect(
		shown and math.abs(shown - rig.session().mission:summary().remaining) < 0.6,
		"the client shows the server's time"
	)
	rig.session().mission:skipTo(3)
	rig.run(2)
	equal(rig.phase(), "Active", "not early")
	local old = rig.session()
	rig.run(2)
	equal(rig.phase(), "Completed", "survived")
	local result = client.state.result
	equal(result.cause, "Survived", "cause")
	equal(result.infectedDefeated, 0, "nothing credited for free")
	expect(result.survivors >= 5, `{result.survivors} humans live`)
	equal(rig.player.Character, nil, "no host is controlled any more")
	expect(not old.ai:isEnabled(), "the infected stand still behind the result")
	local living = old.population:counts().active
	rig.run(5)
	equal(old.population:counts().active, living, "and no more arrive")
	equal(client.state.result.survivedSeconds, result.survivedSeconds, "the result does not change")

	expect(client:restart(), "restart")
	rig.run(3)
	local fresh = rig.session()
	expect(fresh ~= old and #rig.sessions == 2, "one new session")
	equal(rig.phase(), "Active", "in a host again")
	equal(client.state.result, nil, "no old result")
	equal(fresh.mission.state, "Running", "its own mission")
	expect(fresh.mission:elapsed() < 3 and client:missionRemaining() > DURATION - 3.5, "from the start")
	equal(fresh.population:counts().dead, 0, "everyone is back")
	old.mission:update() -- a late callback of the old run
	old:begin()
	expect(not old.ai:isEnabled() and rig.phase() == "Active", "the old run stays over")
	rig.clean("survived")
end)

test("defeating every infected ends the run early", function(options)
	local rig = city(options)
	protect(rig)
	local session = rig.session()
	local records = session.population:records()
	for index, record in records do
		if index > 1 then
			if record.bodyId then
				session:removeBody(record.bodyId)
			end
			record.tier, record.health, record.bodyId = "Dead", 0, nil
		end
	end
	rig.run(1)
	equal(rig.phase(), "Active", "one is left")
	equal(session.mission:summary().infectedLeft, 1, "counted")
	rig.run(1)
	equal(rig.client.state.mission.infectedLeft, 1, "and shown")
	if records[1].bodyId then
		session:removeBody(records[1].bodyId)
	end
	records[1].tier, records[1].health, records[1].bodyId = "Dead", 0, nil
	rig.run(0.5)
	equal(rig.phase(), "Completed", "won")
	equal(rig.client.state.result.cause, "AllDefeated", "early")
	rig.clean("early")
end)

test("a rescue at the end of the time decides the run", function(options)
	local rig = city(options)
	protect(rig)
	rig.session().mission:skipTo(0.5)
	rig.kill()
	rig.run(1)
	equal(rig.phase(), "Emergency", "time is up, nothing is won")
	rig.run(Config.possession.emergencyWindow)
	equal(rig.phase(), "Failed", "lost")
	equal(rig.session().mission.state, "Failed", "for good")
	expect(rig.client:restart(), "restart after a failure")
	rig.run(3)
	equal(rig.phase(), "Active", "playing")
	equal(rig.session().mission.state, "Running", "with a new clock")
	rig.clean("rescue at the end")
end)

test("infected without a rig come to a fight", function(options)
	local rig = city(options)
	protect(rig)
	local session = rig.session()
	local waiting = {}
	for _, record in session.population:records() do
		if record.tier == "Dormant" then
			table.insert(waiting, { record = record, from = record.position, look = record.appearanceId })
		end
	end
	expect(#waiting > 5, `{#waiting} without a rig`)
	-- The timers of the population run with the AI. Keep everyone from moving instead.
	session.ai:setEnabled(true)
	local host = session.registry:bodyOf(rig.client.state.consciousnessId or "")
	local shots = 0
	for _ = 1, 20 do
		for _, body in session.registry:all() do
			if body.controller.kind == "Player" then
				host = body
				body.state.health = body.state.maxHealth
			end
		end
		if host then
			session.ai:shot(host)
			shots += 1
		end
		rig.run(1)
	end
	expect(shots == 20, "it was loud")
	local moved, rigs = 0, 0
	for _, entry in waiting do
		local record = entry.record
		local dx, dz = record.position.x - entry.from.x, record.position.z - entry.from.z
		moved += if dx * dx + dz * dz > 100 then 1 else 0
		rigs += if record.tier == "Active" then 1 else 0
		equal(record.appearanceId, entry.look, "same look")
	end
	expect(moved >= 3, `{moved} came closer`)
	expect(session.population:counts().active <= Config.urban.ai.maxZombies, "within the rig budget")
	rig.clean("migration")
end)

ServerRig.summary("prototype.spec")
