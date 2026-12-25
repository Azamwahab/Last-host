-- Runs the real server scripts against tests/Engine: death, rescue, failure and repeated
-- restarts with rigs and paths still loading. Not evidence of behavior inside Roblox.
local Config = require("../src/shared/Config")
local Engine = require("./Engine")
local PossessionClient = require("../src/client/Core/PossessionClient")

local tests, checks = 0, 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end
local function equal(actual: any, expected: any, label: string)
	expect(actual == expected, `{label} (expected {expected}, got {actual})`)
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = deepCopy(item)
	end
	return result
end

-- A server with one player whose client runs the real client logic.
local function start(options: any): any
	local e = Engine.new(options)
	local rig: any = { e = e, notes = {} }
	rig.client = PossessionClient.new({
		settings = Config.control,
		now = function()
			return e.time
		end,
		sendRequest = function(payload)
			e.remotes.RequestPossession:FireServer(rig.player, deepCopy(payload))
		end,
		sendQuery = function(payload)
			e.remotes.QueryPossession:FireServer(rig.player, deepCopy(payload))
		end,
		sendRestart = function(payload)
			e.remotes.RequestRestart:FireServer(rig.player, deepCopy(payload))
		end,
		notify = function(note)
			table.insert(rig.notes, note.kind)
		end,
	})
	e.receive = function(player, remote, payload)
		if remote == "PossessionEvent" and player == rig.player then
			rig.client:handle(deepCopy(payload))
		end
	end
	e.boot()
	rig.player = e.join("p1")
	rig.client:start()
	e.drain()
	function rig.run(seconds: number)
		local finish = e.time + seconds
		while e.time < finish - 1e-6 do
			e.advance(math.min(0.1, finish - e.time))
			local character = rig.player.Character
			rig.client:update(if character then character:GetAttribute("BodyId") else nil, false)
			e.drain()
		end
	end
	function rig.phase(): string
		return rig.client.state.phase
	end
	function rig.kill()
		rig.player.Character:FindFirstChildOfClass("Humanoid").Health = 0
		e.drain()
	end
	-- Lets the rescue window pass.
	function rig.fail()
		rig.kill()
		rig.run(Config.possession.emergencyWindow + 0.3)
		equal(rig.phase(), "Failed", "mission failed")
	end
	function rig.clean(label: string)
		equal(#e.errors, 0, `{label}: script errors {e.errors[1] or ""}`)
	end
	return rig
end

local function test(name: string, run: (options: any) -> ())
	for _, deferred in { false, true } do
		local ok, err = pcall(run, { deferred = deferred })
		assert(ok, `{name} (deferred signals: {deferred}): {err}`)
	end
	tests += 1
end

test("death, rescue, failure", function(options)
	local rig = start(options)
	rig.run(3)
	equal(rig.phase(), "Active", "playing")
	local first = rig.player.Character
	rig.kill()
	equal(rig.phase(), "Emergency", "told of the death")
	rig.run(0.2)
	local targets = {}
	for id in rig.client.state.targeting.targets do
		table.insert(targets, id)
	end
	expect(#targets > 0, "server offers hosts")
	rig.client:setCandidates(targets)
	rig.client:press()
	rig.e.drain()
	equal(rig.phase(), "Active", "rescued")
	local second = rig.player.Character
	expect(second and second ~= first, "new character")
	equal(second.HumanoidRootPart:GetNetworkOwner(), rig.player, "physics with the player")
	equal(first.HumanoidRootPart:GetNetworkOwner(), nil, "corpse with the server")
	equal(first:FindFirstChildOfClass("Humanoid").Health, 0, "the corpse stays dead")
	rig.fail()
	equal(rig.player.Character, nil, "no character after failure")
	equal(rig.client.state.failure.possessions, 1, "one possession")
	rig.run(Config.ai.corpseSeconds + 2)
	equal(first.Parent, nil, "corpse cleaned up")
	equal(second.Parent, nil, "and the last one, though the player has no body")
	rig.clean("rescue")
end)

test("an idle player is killed by the encounter", function(options)
	local rig = start(options)
	for _ = 1, 120 do
		rig.run(1)
		if rig.phase() == "Failed" then
			break
		end
	end
	equal(rig.phase(), "Failed", "Walkers end the run")
	equal(rig.client.state.failure.infectedDefeated, 0, "nothing credited to an idle player")
	expect(rig.client.state.failure.survivedSeconds > 3, "time counted")
	rig.clean("encounter")
end)

test("repeated restarts leave nothing behind", function(options)
	local rig = start(options)
	local e = rig.e
	e.pathDelay = 1.7 -- paths are still being computed when sessions end
	rig.run(6)
	local before = e.census()
	equal(before.folders, 1, "one arena")
	local sessions = {}
	for cycle = 1, 12 do
		e.rigDelay = if cycle % 3 == 0 then 0.6 else 0.05
		local old = rig.client.state.sessionId
		expect(not sessions[old], "never reused")
		sessions[old] = true
		rig.fail()
		expect(rig.client:restart(), "asks")
		e.remotes.RequestRestart:FireServer(rig.player, { sessionId = old }) -- pressed twice
		e.drain()
		equal(e.census().folders, 1, `cycle {cycle}: old arena gone at once`)
		equal(e.census().handlers, before.handlers, `cycle {cycle}: one set of handlers`)
		if cycle % 4 == 0 then
			rig.run(1) -- fails again before the arena has finished loading
			equal(rig.phase(), "Active", "already playing")
		else
			rig.run(if cycle % 3 == 0 then 14 else 6)
		end
		expect(rig.client.state.sessionId ~= old, "new session")
		equal(rig.phase(), "Active", `cycle {cycle}: playing`)
		local summary = rig.client.state.body
		expect(summary.classId == Config.startingClass and rig.client:cooldownRemaining() == 0, "fresh start")
		equal(rig.client.state.failure, nil, "old result gone")
		expect(rig.player.Character:IsDescendantOf(e.workspace), "body in the arena")
	end
	e.rigDelay = 0.05
	rig.fail()
	rig.client:restart()
	rig.run(6)
	local after = e.census()
	for _, key in { "folders", "rigs", "handlers", "connections" } do
		equal(after[key], before[key], `after restarts: {key}`)
	end
	expect(after.threads <= before.threads + 2, `threads settle ({before.threads} -> {after.threads})`)
	rig.clean("restarts")
end)

test("a start that cannot create rigs fails and can be retried", function(options)
	local rig = start(options)
	local e = rig.e
	rig.run(3)
	rig.fail()
	e.rigFails = function()
		return true
	end
	rig.client:restart()
	rig.run(Config.run.startTimeout + 5)
	equal(rig.phase(), "Failed", "fails instead of hanging")
	equal(rig.client.state.failure.cause, "StartFailed", "with its cause")
	equal(e.census().rigs, 0, "arena empty")
	e.rigFails = nil
	expect(rig.client:restart(), "retry")
	rig.run(3)
	equal(rig.phase(), "Active", "plays again")

	-- A rig request that never comes back in time.
	rig.fail()
	e.rigDelay = Config.run.startTimeout + 20
	rig.client:restart()
	rig.run(Config.run.startTimeout + 2)
	equal(rig.phase(), "Failed", "hanging start is given up")
	rig.run(25)
	equal(e.census().rigs, 0, "its late rigs are destroyed, though it was not replaced yet")
	rig.client:restart()
	rig.run(Config.run.startTimeout + 2)
	equal(rig.phase(), "Failed", "hangs again")
	e.rigDelay = 0.05
	rig.client:restart()
	rig.run(3)
	equal(rig.phase(), "Active", "plays again")
	local rigs = e.census().rigs
	local body = rig.player.Character
	rig.run(25) -- the old rigs arrive now
	equal(rig.player.Character, body, "stale rigs do not take over")
	expect(e.census().rigs <= rigs, "and are destroyed")
	rig.clean("failed start")
end)

test("leaving and joining around a failed run", function(options)
	local rig = start(options)
	local e = rig.e
	rig.run(3)
	local second = e.join("p2")
	rig.run(2)
	rig.fail()
	rig.client:restart()
	rig.run(1)
	equal(rig.phase(), "Failed", "a living player's run is not reset")
	equal(rig.client.state.notice.code, "OthersActive", "and the reason is shown")
	expect(second.Character ~= nil, "second player keeps playing")
	e.leave(second)
	rig.run(1)
	rig.client:restart()
	rig.run(3)
	equal(rig.phase(), "Active", "alone, restart works")
	e.leave(rig.player)
	rig.run(2)
	equal(e.census().folders, 1, "server idles")
	local errors = #e.errors
	rig.player = e.join("p3")
	rig.run(3)
	expect(rig.player.Character ~= nil and #e.errors == errors, "a new player gets a body")
	e.shutdown()
	rig.run(2)
	local census = e.census()
	equal(census.folders, 0, "shutdown removes the arena")
	equal(e.pathsRunning or 0, 0, "no paths left")
	expect(census.threads <= 1, `no loops left ({census.threads})`)
	rig.clean("players")
end)

test("test bench survival cases", function(options)
	local rig = start({ deferred = options.deferred, devTest = true })
	local e = rig.e
	rig.run(3)
	local function command(name: string)
		local storage = e.remotes.Parent
		storage.LastHostDevTest:FireServer(rig.player, name)
		e.drain()
	end
	local function hosts(): number
		local total = 0
		for _ in rig.client.state.targeting.targets do
			total += 1
		end
		return total
	end
	local function again()
		rig.run(Config.possession.emergencyWindow + 1)
		equal(rig.phase(), "Failed", "run over")
		expect(rig.client:restart(), "restart")
		rig.run(4)
		equal(rig.phase(), "Active", "restarted into the same mode")
	end
	local function rescue()
		local ids = {}
		for id in rig.client.state.targeting.targets do
			table.insert(ids, id)
		end
		table.sort(ids)
		rig.client:setCandidates(ids)
		rig.client:press()
		e.drain()
	end

	command("KillPlayer")
	rig.run(0.2)
	expect(rig.phase() == "Emergency" and hosts() == 1, `one eligible host ({hosts()})`)
	rescue()
	equal(rig.phase(), "Active", "rescued")
	command("KillPlayer")
	again()

	command("KillPlayerOnCooldown")
	rig.run(0.2)
	rescue()
	equal(rig.phase(), "Active", "cooldown does not matter")
	command("KillPlayer")
	again()

	for _, name in { "KillPlayerAlone", "KillPlayerUnreachable" } do
		command(name)
		rig.run(0.3)
		expect(rig.phase() == "Emergency" and hosts() == 0, `{name}: nobody eligible`)
		again()
	end

	command("KillPlayerThenHost")
	rig.run(0.2)
	equal(hosts(), 1, "eligible at first")
	rig.run(1.6)
	equal(hosts(), 0, "then dead")
	again()

	command("DuplicateDeaths")
	local ends = rig.client.state.emergency.endsAt
	rig.run(2.4)
	equal(rig.client.state.emergency.endsAt, ends, "countdown not extended")
	again()

	command("FailNextAttach")
	rig.run(0.2)
	rescue()
	equal(rig.phase(), "Emergency", "refused once")
	rig.run(0.2)
	rescue()
	equal(rig.phase(), "Active", "second attempt works")

	command("RestartCycles")
	rig.run(60)
	local cycles = 0
	for _, line in e.prints do
		if line:find("restart %d: accepted, repeat RateLimited, state=Active folders=1") then
			cycles += 1
		end
	end
	equal(cycles, 5, "five clean restarts reported")
	rig.clean("test bench")
end)

print(`server.spec: {tests} scenarios, each with immediate and deferred signals, {checks} checks passed`)
