-- Simulated tests of death, rescue, mission failure, run statistics and restart.
local Config = require("../src/shared/Config")
local HudModel = require("../src/client/Core/HudModel")
local Layout = require("../src/client/Core/Layout")
local PossessionClient = require("../src/client/Core/PossessionClient")
local PossessionProtocol = require("../src/shared/PossessionProtocol")
local RunLifecycle = require("../src/server/Core/RunLifecycle")
local Targeting = require("../src/client/Core/Targeting")
local World = require("./World")

local tests = 0
local expect, equal = World.expect, World.equal
local WINDOW = Config.possession.emergencyWindow

local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local function count(list: { any }, kind: string): number
	local total = 0
	for _, item in list do
		if (item.type or item.kind) == kind then
			total += 1
		end
	end
	return total
end

-- A player whose first host has just died at x = 0.
local function fallen(): (any, any, any)
	local w = World.new()
	local host = w.soldier(0, { ammo = { AssaultRifle = 11 } })
	local who = w.player(host)
	w.vitals:damage(host.id, 1000)
	return w, who, host
end

-- Server ------------------------------------------------------------------------------

test("one emergency per death, whatever reports it", function()
	local w = World.new()
	local host, friend = w.soldier(0), w.body(5)
	local who = w.player(host)
	who.resources.energy = 7
	w.act(who, "Fire", friend)
	w.act(who, "Reload")
	expect(host.state.reload, "reloading")
	local waiting = w.service:begin(who.id, w.ask(who, friend))
	w.vitals:damage(host.id, 1000)

	equal(who.phase, "Emergency", "entered")
	equal(count(w.events, "EmergencyStarted"), 1, "announced once")
	local emergency = who.emergency
	equal(emergency.endsAt, w.time + WINDOW, "fixed deadline")
	equal(emergency.anchor.root.x, 0, "remembers where")
	expect(host.controller.kind == "Unavailable" and host.controller.reason == "Dead", "body is dead")
	equal(host.state.reload, nil, "reload cancelled")
	equal(w.registry:bodyOf(who.id), nil, "controls nothing")
	equal(w.owner[host.handle], nil, "physics back with the server")
	equal(w.service:commit(waiting.transferId).code, "UnknownTransfer", "earlier transfer cancelled")
	expect(who.id == "S:C1" and who.resources.energy == 7, "consciousness unchanged")
	expect(not w.act(who, "Fire", friend).ok, "no combat without a body")

	w.wait(1)
	local events = #w.events
	w.service:bodyLost(host.id, "Dead")
	w.vitals:observe(host.id, 0)
	w.vitals:damage(host.id, 5)
	w.service:bodyLost(host.id, "Removed") -- the corpse is cleaned up
	w.service:bodyLost(host.id, "Dead")
	expect(who.emergency == emergency and emergency.endsAt == 1000 + WINDOW, "never restarted or extended")
	equal(#w.events, events, "nothing more sent")
end)

test("only a death opens a rescue", function()
	local w = World.new()
	local host, friend = w.body(0), w.body(5)
	local who = w.player(host)
	w.service:bodyLost(host.id, "Removed")
	expect(who.phase == "Failed" and who.result.cause == "HostRemoved", "cleanup is not a death")
	equal(w.service:request(who.id, w.askRescue(who, friend)).code, "RunOver", "no rescue")

	w = World.new()
	who = w.player(w.body(0))
	w.service:removeConsciousness(who.id)
	equal(count(w.events, "EmergencyStarted") + count(w.events, "RunFailed"), 0, "leaving is not a death")

	w = World.new()
	host = w.body(0)
	who = w.player(host)
	w.service:close()
	w.service:bodyLost(host.id, "Dead")
	equal(count(w.events, "EmergencyStarted"), 0, "closing is not a death")
	equal(w.character[who.id], nil, "closing takes the character away")

	w = World.new()
	host = w.body(0)
	w.onAnchor = function()
		error("rig is gone")
	end
	who = w.player(host)
	w.vitals:damage(host.id, 1000)
	expect(who.phase == "Failed" and who.result.cause == "HostRemoved", "unknown position fails closed")

	w = World.new()
	host = w.body(0)
	w.service:bodyLost(host.id, "Dead")
	equal(#w.events, 0, "an AI death concerns nobody")
end)

test("rescue keeps both identities, whatever the cooldown was", function()
	local w = World.new()
	local first, second = w.body(0), w.soldier(1)
	local who = w.player(first)
	expect(w.service:request(who.id, w.ask(who, second)).ok, "ordinary possession")
	expect(who.cooldownEndsAt > w.time, "on cooldown")
	who.resources.synchronization = 3
	local target = w.soldier(60, { health = 41, infection = 22, ammo = { AssaultRifle = 9, Shotgun = 2 } })
	local reserve = target.state.reserve.AssaultRifle
	w.vitals:damage(second.id, 1000)
	w.wait(1)
	local result = w.service:request(who.id, w.askRescue(who, target))
	expect(result.ok, `accepted during cooldown ({result.code})`)
	equal(who.phase, "Active", "active")
	expect(who.emergency == nil and who.resources.synchronization == 3, "consciousness kept")
	local s = target.state
	expect(
		s.health == 41 and s.infection == 22 and s.ammo.AssaultRifle == 9 and s.ammo.Shotgun == 2,
		"body kept"
	)
	equal(s.reserve.AssaultRifle, reserve, "reserve kept")
	equal(who.cooldownEndsAt, w.time + Config.possession.cooldown, "ordinary cooldown starts")
	equal(second.controller.reason, "Dead", "the old host stays dead")
	expect(not w.handoff:isCurrent(target.handle.lease), "AI let go")
	equal(w.events[#w.events].previousBodyId, second.id, "client can blend from the dead host")
	w.checkOwnership("rescued")

	-- A second death is a new emergency with its own window.
	w.wait(1)
	local before = first.state.health
	w.vitals:damage(target.id, 1000)
	expect(who.emergency.id == "S:E2" and who.emergency.endsAt == w.time + WINDOW, "new window")
	expect(w.service:request(who.id, w.askRescue(who, first)).ok, "no charge limit")
	equal(first.state.health, before, "returns to a living earlier host as it was")
end)

test("deadline is the server's", function()
	local w, who = fallen()
	local friend = w.body(5)
	w.wait(WINDOW)
	w.service:update()
	equal(who.phase, "Emergency", "still open at the deadline")
	expect(w.service:request(who.id, w.askRescue(who, friend)).ok, "accepted at the deadline")

	w, who = fallen()
	friend = w.body(5)
	local late = w.askRescue(who, friend, { remaining = 99, endsAt = 1e9, anchor = { x = 5 } })
	w.wait(WINDOW + 0.01)
	equal(w.service:request(who.id, late).code, "EmergencyExpired", "refused after it")
	expect(who.phase == "Failed" and friend.controller.kind == "AI", "and the run is over")

	w, who = fallen()
	friend = w.body(5)
	local begun = w.service:begin(who.id, w.askRescue(who, friend))
	expect(begun.ok, "validated in time")
	w.wait(WINDOW + 0.01)
	equal(w.service:commit(begun.transferId).code, "EmergencyExpired", "too late to commit")
	equal(friend.controller.kind, "AI", "target untouched")
end)

test("eligibility is judged by the server from where the host died", function()
	local w, who, host = fallen()
	local function refused(target: any, code: string, overrides: any?)
		who.requestTokens = Config.possession.requestBurst -- the rate limit is tested elsewhere
		equal(w.service:request(who.id, w.askRescue(who, target, overrides)).code, code, code)
		equal(who.phase, "Emergency", `{code}: emergency goes on`)
	end
	local friend = w.body(5)
	host.handle.x = 150 -- the corpse slides away; the anchor does not
	refused(w.body(Config.possession.emergencyRange + 1), "OutOfRange")
	refused(w.body(9, { occluded = true }), "Obstructed")
	refused(w.walker(4), "ClassNotPermitted")
	refused(w.body(4, { unavailable = "Disabled" }), "TargetUnavailable")
	refused(host, "TargetUnavailable")
	refused(friend, "SourceMismatch", { sourceBodyId = friend.id })
	refused(friend, "NoEmergency", { emergencyId = "S:E99" })
	refused({ id = "S:B99" }, "TargetNotFound")
	equal(who.emergency.endsAt, 1000 + WINDOW, "refusals never move the deadline")

	w, who = fallen()
	friend = w.body(Config.possession.emergencyRange)
	equal(w.service:request(who.id, w.ask(who, friend)).code, "EmergencyActive", "ordinary request")
	expect(w.service:request(who.id, w.askRescue(who, friend)).ok, "eligible at the limit")
	w.wait(20)
	equal(
		w.service:request(who.id, w.ask(who, w.body(90), { emergencyId = "S:E1" })).code,
		"NoEmergency",
		"a finished emergency cannot skip the rules again"
	)
end)

test("the server lists rescue hosts", function()
	local w, who = fallen()
	local near, far = w.body(5), w.body(80)
	w.body(150)
	w.walker(3)
	w.body(7, { occluded = true })
	w.service:query(who.id, { kind = "Targets", queryId = 1 })
	local event = w.events[#w.events]
	equal(#event.targets, 2, "only what could be possessed")
	expect(event.targets[1].bodyId == near.id or event.targets[2].bodyId == near.id, "near host")
	expect(event.targets[1].bodyId == far.id or event.targets[2].bodyId == far.id, "far host")
	expect(event.emergency.remaining == WINDOW and event.emergency.anchor.x == 0, "with the emergency")
end)

test("target lost or contested before the transfer completes", function()
	local w, who = fallen()
	local friend, other = w.body(5), w.body(8)
	local begun = w.service:begin(who.id, w.askRescue(who, friend))
	w.vitals:damage(friend.id, 1000)
	equal(w.service:commit(begun.transferId).code, "TargetUnavailable", "died first")
	w.wait(0.2)
	begun = w.service:begin(who.id, w.askRescue(who, other))
	local rival = w.player(w.body(9))
	expect(w.service:request(rival.id, w.ask(rival, other)).ok, "a rival is faster")
	equal(w.service:commit(begun.transferId).code, "TargetOccupied", "contested")
	equal(w.registry:bodyOf(rival.id), other, "rival keeps it")
	expect(who.phase == "Emergency" and who.emergency.endsAt == 1000 + WINDOW, "window unchanged")

	-- Taken and given back in between: the same body, but a different control period.
	w, who = fallen()
	friend = w.body(5)
	begun = w.service:begin(who.id, w.askRescue(who, friend))
	local visitor = w.player(friend)
	w.service:removeConsciousness(visitor.id)
	equal(w.service:commit(begun.transferId).code, "TargetChanged", "changed hands")

	-- Two dying players want the same body.
	w, who = fallen()
	local second = w.player(w.body(1))
	friend = w.body(5)
	w.vitals:damage(w.registry:bodyOf(second.id).id, 1000)
	local a = w.service:begin(who.id, w.askRescue(who, friend))
	local b = w.service:begin(second.id, w.askRescue(second, friend))
	expect(w.service:commit(a.transferId).ok, "first wins")
	expect(not w.service:commit(b.transferId).ok, "second loses")
	equal(second.phase, "Emergency", "and may still find another")
	w.checkOwnership("contention")
end)

test("failed emergency transfer returns to the same emergency", function()
	local w, who, host = fallen()
	local friend = w.body(5, { health = 44 })
	local deadline = who.emergency.endsAt
	w.onAttach = function(id, body)
		w.character[id] = body.handle
		w.owner[body.handle] = id
		error("refused")
	end
	equal(w.service:request(who.id, w.askRescue(who, friend)).code, "TransferFailed", "fails")
	expect(who.phase == "Emergency" and who.emergency.endsAt == deadline, "same deadline")
	equal(w.character[who.id], nil, "no character left behind")
	expect(friend.controller.kind == "AI" and friend.state.health == 44, "target back with AI")
	expect(w.handoff:isCurrent(friend.handle.lease), "and running")
	equal(host.controller.reason, "Dead", "the dead host is not given back")
	w.checkOwnership("failed rescue")
	w.onAttach = nil
	w.wait(1)
	expect(w.service:request(who.id, w.askRescue(who, friend)).ok, "retry works")

	-- The target dies inside the engine step.
	w, who = fallen()
	friend = w.body(5)
	w.onAttach = function(_, body)
		w.vitals:damage(body.id, 1000)
	end
	equal(w.service:request(who.id, w.askRescue(who, friend)).code, "TransferFailed", "target died")
	expect(who.phase == "Emergency" and friend.controller.reason == "Dead", "no control of the dead")
	equal(count(w.events, "EmergencyStarted"), 1, "that death was not ours")

	-- Nothing can be cleaned up: end the run instead of guessing.
	w, who = fallen()
	friend = w.body(5)
	w.onAttach = function()
		error("broken")
	end
	w.onRelease = function()
		error("broken")
	end
	w.service:request(who.id, w.askRescue(who, friend))
	expect(who.phase == "Failed" and who.result.cause == "LinkLost", "fails closed")
end)

test("death during an ordinary transfer", function()
	local w = World.new()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	w.onDetach = function(body)
		if body == a then
			w.onDetach = nil
			w.service:bodyLost(b.id, "Dead")
			w.service:bodyLost(a.id, "Dead")
		end
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "both die")
	expect(who.phase == "Emergency" and who.emergency.bodyId == a.id, "one emergency, for the source")
	equal(count(w.events, "EmergencyStarted"), 1, "announced once")
	equal(w.character[who.id], nil, "no dead character")
end)

test("failure is final and counted once", function()
	local w, who = fallen()
	local friend = w.body(5)
	w.wait(WINDOW + 0.1)
	for _ = 1, 5 do
		w.service:update()
	end
	w.service:fail(who.id, "StartFailed")
	equal(count(w.events, "RunFailed"), 1, "announced once")
	local result = who.result
	expect(
		result.cause == "EmergencyExpired" and math.abs(result.survivedSeconds - WINDOW - 0.1) < 1e-6,
		"first cause kept"
	)
	w.wait(30)
	w.service:snapshot(who.id, 1)
	equal(w.events[#w.events].result, result, "same figures later")
	equal(w.service:request(who.id, w.ask(who, friend)).code, "RunOver", "no possession")
	equal(w.service:request(who.id, w.askRescue(who, friend)).code, "RunOver", "no rescue")
	expect(not w.service:embody(who.id, friend.id) and friend.controller.kind == "AI", "no revival")
end)

test("statistics count direct contribution only", function()
	local w = World.new()
	local host, friend = w.soldier(0), w.soldier(2)
	local who = w.player(host)
	local function hit(attacker: any, target: any, damage: number)
		local applied, killed = w.vitals:damage(target.id, damage)
		w.stats:damaged({ attackerId = attacker.id, targetId = target.id, applied = applied, killed = killed })
	end
	local settled = w.stats
	hit(host, w.walker(5), 100) -- own kill
	hit(friend, w.walker(5), 100) -- an ally's kill
	local assisted = w.walker(5)
	hit(host, assisted, 25)
	hit(friend, assisted, 75) -- enough of a share
	local grazed = w.walker(5)
	hit(host, grazed, 10)
	hit(friend, grazed, 90) -- not enough
	hit(host, w.body(6), 200) -- not an infected
	w.wait(12)
	expect(w.service:request(who.id, w.ask(who, friend)).ok, "possess")
	hit(host, w.walker(5), 100) -- the body left behind is AI again
	hit(friend, w.walker(5), 100) -- the new one is ours
	w.vitals:damage(friend.id, 1000)
	w.wait(1)
	expect(w.service:request(who.id, w.askRescue(who, host)).ok, "rescue")
	w.vitals:damage(host.id, 1000)
	w.wait(WINDOW + 1)
	w.service:update()
	local result = who.result
	equal(result.infectedDefeated, 3, "own kills and one assist")
	equal(result.possessions, 1, "one ordinary transfer, not the first host")
	equal(result.rescues, 1, "and one rescue")
	equal(result.survivors, 0, "no human is left")
	equal(result.survivedSeconds, 12 + 1 + WINDOW + 1, "from first control to failure")
	equal(settled:settle(who.id), settled:settle(who.id), "frozen")
end)

-- Client ------------------------------------------------------------------------------

local function linked(): any
	local w = World.new()
	local host, friend = w.soldier(0), w.body(5)
	local who = w.service:addConsciousness(1)
	local link: any =
		{ w = w, who = who, host = host, friend = friend, up = {}, down = {}, notes = {}, restarts = {} }
	link.client = PossessionClient.new({
		settings = Config.control,
		now = function()
			return w.time
		end,
		sendRequest = function(payload)
			table.insert(link.up, { "request", table.clone(payload) })
		end,
		sendQuery = function(payload)
			table.insert(link.up, { "query", table.clone(payload) })
		end,
		sendRestart = function(payload)
			table.insert(link.restarts, payload)
		end,
		notify = function(note)
			table.insert(link.notes, note)
		end,
	})
	w.deliver = function(event)
		table.insert(link.down, table.clone(event))
	end
	function link.flush()
		while #link.up > 0 or #link.down > 0 do
			local message = table.remove(link.up, 1)
			if message and message[1] == "request" then
				w.service:request(who.id, message[2])
			elseif message then
				w.service:query(who.id, message[2])
			end
			local event = table.remove(link.down, 1)
			if event then
				link.client:handle(event)
			end
		end
	end
	function link.tick(seconds: number)
		w.wait(seconds)
		w.service:update()
		local body = w.registry:bodyOf(who.id)
		link.client:update(if body then body.id else nil, false)
		link.flush()
	end
	function link.view(): any
		return HudModel.build(link.client.state, 0, nil, false, link.client:emergencyRemaining())
	end
	link.client:start()
	w.service:embody(who.id, host.id)
	link.flush()
	return link
end

test("client: rescue with one press", function()
	local link = linked()
	link.client:press()
	link.flush() -- targeting open when the host dies
	link.w.vitals:damage(link.host.id, 1000)
	link.flush()
	local state = link.client.state
	equal(state.phase, "Emergency", "told")
	expect(state.targeting.open and state.targeting.targets[link.friend.id], "targeting opens by itself")
	equal(count(link.notes, "disembodied"), 1, "camera told once")
	link.client:setCandidates({ link.friend.id })
	equal(state.targeting.selectedId, link.friend.id, "best host preselected")
	local view = link.view()
	expect(view.emergency.countdown == "3.0" and view.emergency.fraction == 1, "countdown")
	equal(view.emergency.detail, "1 host in reach", "hosts")
	expect(view.target.title == "Civilian" and view.host == nil and view.weapon == nil, "class and health")
	equal(view.possess.label, "LINK", "one action")
	link.client:cancel()
	expect(state.targeting.open and state.targeting.selectedId, "cannot be closed by accident")
	link.client:press()
	link.flush()
	equal(state.phase, "Active", "rescued")
	equal(state.body.bodyId, link.friend.id, "in the new host")
	expect(state.emergency == nil and link.view().emergency == nil, "countdown gone")
end)

test("client: target dies, best remaining one follows", function()
	local link = linked()
	local second = link.w.body(8)
	link.w.vitals:damage(link.host.id, 1000)
	link.flush()
	link.client:setCandidates({ link.friend.id, second.id })
	link.w.vitals:damage(link.friend.id, 1000) -- dies while selected
	link.client:press()
	link.flush()
	local state = link.client.state
	expect(state.phase == "Emergency" and state.pending == nil, "refused, input free")
	equal(state.notice.code, "TargetUnavailable", "reason")
	expect(state.targeting.open and not state.targeting.targets[link.friend.id], "list renewed")
	link.client:setCandidates({ second.id })
	link.client:press()
	link.flush()
	equal(state.body.bodyId, second.id, "second choice works")
end)

test("client: lost messages, expiry and late news", function()
	local link = linked()
	local w, state = link.w, link.client.state
	w.vitals:damage(link.host.id, 1000)
	link.down = {} -- EmergencyStarted never arrives
	for _ = 1, 7 do
		w.wait(0.1)
		link.client:update(link.host.id, true) -- the rig is seen dead
	end
	link.flush()
	equal(state.phase, "Emergency", "asks as soon as the rig is dead")
	expect(link.client:emergencyRemaining() <= WINDOW - 0.6, "remaining time is the server's")

	link.client:setCandidates({ link.friend.id })
	link.client:press()
	link.up = {} -- the request is lost
	link.tick(Config.control.emergencyRequestTimeout + 0.1)
	expect(state.pending == nil and state.targeting.open, "released in time to try again")

	local ends = state.emergency.endsAt
	link.client:handle({
		type = "Snapshot",
		sessionId = "S",
		revision = state.revision,
		phase = "Emergency",
		cooldownRemaining = 0,
		emergency = { id = state.emergency.id, bodyId = link.host.id, remaining = 99 },
	})
	equal(state.emergency.endsAt, ends, "late news never adds time")

	link.tick(WINDOW)
	equal(state.phase, "Failed", "over")
	expect(not state.targeting.open and state.pending == nil and state.emergency == nil, "nothing stuck")
	link.client:press()
	link.client:cycle()
	link.client:cancel()
	equal(#link.up, 0, "possession controls do nothing")
	local result = link.view().result
	expect(result.title == "MISSION FAILED" and result.button == "RESTART", "panel")
	equal(result.stats[1].value, "0:04", "duration, from the server")
	equal(link.view().emergency, nil, "no countdown")
end)

test("client: countdown without an answer cannot act on its own", function()
	local link = linked()
	link.w.vitals:damage(link.host.id, 1000)
	link.flush()
	link.w.wait(WINDOW + 0.5)
	link.client:update(nil, false)
	equal(link.client.state.phase, "Emergency", "waits for the server's word")
	equal(link.view().emergency.countdown, "0.0", "shows zero")
	expect(#link.up > 0, "and asks for it")
end)

test("client: restart", function()
	local link = linked()
	local client, state = link.client, link.client.state
	expect(not client:restart(), "not while playing")
	link.w.vitals:damage(link.host.id, 1000)
	link.flush()
	expect(not client:restart(), "not during a rescue")
	link.tick(WINDOW + 0.1)
	expect(client:restart() and not client:restart(), "one request")
	equal(#link.restarts, 1, "sent once")
	equal(link.view().result.button, "RESTARTING", "shown")
	link.w.service:tell(link.who.id, { type = "RestartRejected", code = "OthersActive" })
	link.flush()
	equal(link.view().result.status, "Another player is still alive", "refusal explained")
	expect(client:restart(), "may ask again")
	link.tick(Config.control.restartTimeout + 0.1)
	expect(not client:isRestarting(), "an unanswered request is released")

	client:restart()
	local late = table.clone(link.w.events[#link.w.events])
	late.revision = 999
	client:handle({
		type = "Snapshot",
		sessionId = "Next",
		revision = 0,
		phase = "Disembodied",
		cooldownRemaining = 0,
		lastRequestId = 0,
	})
	equal(count(link.notes, "sessionChanged"), 1, "new session")
	expect(state.result == nil and not client:isRestarting() and not state.hadBody, "clean state")
	client:handle(late)
	late.type = "Snapshot"
	client:handle(late)
	expect(state.sessionId == "Next" and state.phase == "Disembodied", "the old session is ignored for good")
	client:handle({
		type = "ControlGranted",
		sessionId = "Next",
		revision = 1,
		phase = "Active",
		bodyId = "Next:B1",
		body = {
			bodyId = "Next:B1",
			classId = "Civilian",
			health = 80,
			maxHealth = 80,
			infection = 0,
			equipment = {},
			ammo = {},
		},
		cooldownRemaining = 0,
	})
	client:requestTarget("Next:B2")
	equal(link.up[#link.up][2].requestId, 1, "request sequence restarts")
end)

test("every code has a readable message", function()
	for _, list in { PossessionProtocol.failureCauses, PossessionProtocol.completionCauses } do
		for _, cause in list do
			local view = HudModel.build(
				{
					phase = "Failed",
					targeting = {},
					result = {
						cause = cause,
						survivedSeconds = 0,
						possessions = 0,
						rescues = 0,
						infectedDefeated = 0,
						survivors = 0,
					},
				} :: any,
				0,
				nil,
				false
			)
			expect(view.result and view.result.cause ~= "Consciousness lost", `{cause} is explained`)
		end
	end
	for _, code in PossessionProtocol.restartCodes do
		if code ~= "InvalidRequest" then
			expect(HudModel.message(code) ~= HudModel.message("?"), `{code} has a message`)
		end
	end
end)

test("hidden hosts come after visible ones, in an emergency only", function()
	local list = {
		{ id = "behind", angle = 3, distance = 5, visible = false },
		{ id = "seen", angle = 1, distance = 9, visible = true },
	}
	equal(table.concat(Targeting.rank(list), ","), "seen", "ordinary")
	equal(table.concat(Targeting.rank(list, nil, true), ","), "seen,behind", "emergency")
end)

test("emergency and result layout", function()
	local function overlap(a: any, b: any): boolean
		return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
	end
	for _, size in { { 640, 360 }, { 720, 400 }, { 844, 390 }, { 1280, 720 }, { 1920, 1080 } } do
		for _, touch in { true, false } do
			local width, height = size[1], size[2]
			local layout: any = Layout.compute(width, height, touch, true)
			local label = `{width}x{height} {touch}`
			local names = { "emergency", "target", "notice", "possess", "cycle", "cancel" }
			local centre = { x = width / 2 - 12, y = height / 2 - 12, w = 24, h = 24 }
			for i, name in names do
				local rect = layout[name]
				expect(rect.x >= 0 and rect.y >= 0, `{label}: {name} on screen`)
				expect(rect.x + rect.w <= width and rect.y + rect.h <= height, `{label}: {name} fits`)
				expect(not overlap(rect, centre), `{label}: {name} clear of the crosshair`)
				for j = i + 1, #names do
					expect(not overlap(rect, layout[names[j]]), `{label}: {name} / {names[j]}`)
				end
			end
			local card, button = layout.result, layout.restart
			expect(card.y >= 0 and card.y + card.h <= height and card.w <= width, `{label}: result card fits`)
			expect(button.h >= 48 and button.w >= 48, `{label}: restart is easy to hit`)
			expect(
				button.x >= card.x and button.y >= card.y and button.y + button.h <= card.y + card.h,
				`{label}: restart inside the card`
			)
		end
	end
end)

-- Restart -----------------------------------------------------------------------------

-- Sessions here only record what the lifecycle did to them. Steps wait until run.
local function arena(): any
	local a: any = { time = 0, sessions = {}, steps = {}, ready = {}, order = {}, playable = true }
	a.life = RunLifecycle.new({
		settings = Config.run,
		open = function()
			if a.broken then
				error("no session")
			end
			local session: any =
				{ id = `S{#a.sessions + 1}`, phases = {}, told = {}, over = false, closed = 0 }
			function session:addPlayer(player)
				if a.noBody then
					self.phases[player] = "Failed"
					return false
				end
				if not self.over then
					self.phases[player] = "Active"
				end
				return not self.over
			end
			function session:removePlayer(player)
				self.phases[player] = nil
			end
			function session:phaseOf(player)
				return self.phases[player]
			end
			function session:tell(_, event)
				table.insert(self.told, event.code)
			end
			function session:abort()
				self.over = true
				for player in self.phases do
					self.phases[player] = "Failed"
				end
			end
			function session:isSpent()
				return self.over
			end
			function session:close()
				self.over = true
				self.closed += 1
				table.insert(a.order, `close {self.id}`)
				if a.closeFails then
					error("close failed")
				end
			end
			table.insert(a.sessions, session)
			table.insert(a.order, `open {session.id}`)
			return session
		end,
		populate = function()
			return a.playable
		end,
		ready = function(session)
			table.insert(a.ready, session.id)
		end,
		spawn = function(step)
			table.insert(a.steps, step)
		end,
		now = function()
			return a.time
		end,
		log = function() end,
	})
	function a.run()
		local steps = a.steps
		a.steps = {}
		for _, step in steps do
			step()
		end
	end
	function a.ask(player: string, id: string?): string?
		a.time += 1
		return a.life:request(player, { sessionId = id or a.life.session.id })
	end
	a.life:start()
	a.run()
	return a
end

test("restart: authorization and duplicates", function()
	local a = arena()
	a.life:addPlayer("p1")
	a.life:addPlayer("p1")
	a.life:addPlayer("p2")
	a.run()
	equal(a.life:state(), "Active", "playing")
	local s1 = a.sessions[1]
	equal(a.ask("p1"), "NotFinished", "not while alive")
	s1.phases.p1 = "Emergency"
	equal(a.ask("p1"), "NotFinished", "not during a rescue")
	s1.phases.p1 = "Failed"
	equal(a.ask("p1"), "OthersActive", "nobody else's run is reset")
	s1.phases.p2 = "Failed"
	equal(a.ask("p2"), "NotOwner", "the first player decides")
	equal(a.ask("stranger"), "SessionClosed", "strangers are ignored")
	for _, bad in { false :: any, {}, { sessionId = 5 }, "S1" } do
		a.time += 1
		equal(a.life:request("p1", bad), "InvalidRequest", "malformed")
	end
	equal(a.ask("p1", "S0"), "SessionMismatch", "wrong session")
	equal(#a.sessions, 1, "nothing restarted so far")
	local told = #s1.told
	equal(a.life:request("p1", { sessionId = "S1" }), "RateLimited", "too soon")
	equal(#s1.told, told, "without a reply")

	equal(a.ask("p1"), nil, "accepted")
	equal(table.concat(a.order, ", "), "open S1, open S2, close S1", "replaced in one step")
	equal(a.ask("p1", "S1"), "SessionMismatch", "a repeat names the old session")
	equal(a.ask("p1"), "RestartInProgress", "and the new one is starting")
	equal(#a.sessions, 2, "one restart")
	a.run()
	expect(a.life:state() == "Active" and a.life.restarts == 1, "running")
	expect(a.sessions[2].phases.p1 == "Active" and a.sessions[2].phases.p2 == "Active", "everyone moved")
	a.life:removePlayer("p1")
	a.sessions[2].phases.p2 = "Failed"
	equal(a.ask("p2"), nil, "the next player inherits the button")
end)

test("restart: late steps of an old run change nothing", function()
	local a = arena()
	a.life:addPlayer("p1")
	a.run()
	a.sessions[1].phases.p1 = "Failed"
	a.ask("p1")
	local stale = a.steps -- S2 hangs while it loads
	a.steps = {}
	a.time += Config.run.startTimeout + 1
	a.life:update()
	expect(a.sessions[2].over, "a hanging start is given up")
	a.sessions[2].phases.p1 = "Failed"
	equal(a.life:state(), "Over", "and can be retried")
	equal(a.ask("p1"), nil, "retry")
	local ready = #a.ready
	for _, step in stale do
		step()
	end
	expect(#a.ready == ready and a.life:state() == "Starting", "the late steps do not finish S3")
	a.run()
	expect(a.life:state() == "Active" and a.ready[#a.ready] == "S3", "S3 starts by itself")
end)

test("restart: partial failures", function()
	local a = arena()
	a.life:addPlayer("p1")
	a.run()
	a.sessions[1].phases.p1 = "Failed"
	a.broken = true
	equal(a.ask("p1"), "RestartFailed", "session could not open")
	expect(a.sessions[1].closed == 0 and a.life:state() == "Over", "the old one still answers")
	a.broken = false
	a.playable = false
	a.closeFails = true
	equal(a.ask("p1"), nil, "a failing close does not stop the restart")
	a.run()
	expect(a.sessions[2].over and a.life:state() == "Over", "an empty arena is a failed start")
	a.playable = true
	a.noBody = true
	equal(a.ask("p1"), nil, "again")
	a.run()
	equal(a.life:state(), "Over", "no body, no run")
	a.noBody = false
	equal(a.ask("p1"), nil, "again")
	a.run()
	equal(a.life:state(), "Active", "recovers")

	a.life:close()
	a.life:close()
	equal(a.sessions[4].closed, 1, "closed once")
	expect(a.life:state() == "Closed" and a.ask("p1", "S4") == "SessionClosed", "final")
end)

test("restart: many cycles leave one session", function()
	local a = arena()
	a.life:addPlayer("p1")
	a.run()
	for cycle = 1, 25 do
		a.life.session.phases.p1 = "Failed"
		equal(a.ask("p1"), nil, `cycle {cycle}`)
		if cycle % 2 == 0 then
			a.run()
		else
			a.run()
			a.life:update()
		end
	end
	for index, session in a.sessions do
		equal(session.closed, if index == #a.sessions then 0 else 1, `session {index}`)
	end
	equal(#a.steps, 0, "nothing left to run")
end)

print(`survival.spec: {tests} simulated tests, {World.checks} checks passed`)
