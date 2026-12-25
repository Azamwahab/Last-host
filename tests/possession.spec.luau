-- Simulated tests: the engine is a test double. Passing here says nothing about real
-- Player.Character, physics or network ownership behavior.
local Config = require("../src/shared/Config")
local PossessionProtocol = require("../src/shared/PossessionProtocol")
local World = require("./World")

local tests = 0
local expect, equal = World.expect, World.equal
local newWorld = World.new

local knownCodes = {}
for _, code in PossessionProtocol.rejectionCodes do
	knownCodes[code] = true
end

local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local function rejected(world: any, result: any, code: string)
	equal(result.ok, false, `{code} is rejected`)
	equal(result.code, code, "rejection code")
	expect(knownCodes[code], `{code} is in the protocol`)
	world.checkOwnership(code)
end

test("registration and identity", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	expect(a.id ~= b.id, "body IDs are unique")
	local good = { health = 1, maxHealth = 1, infection = 0, ammo = {}, equipment = {} }
	local duplicate = w.registry:register({ classId = "Civilian", handle = a.handle, state = good })
	equal(duplicate, nil, "same rig cannot register twice")
	for label, change in
		{
			health = { health = 0 },
			overfull = { health = 2 },
			nan = { health = 0 / 0 },
			infection = { infection = 101 },
			ammo = { ammo = { Pistol = -1 } },
		} :: { [string]: any }
	do
		local state: any = table.clone(good)
		for k, v in change do
			state[k] = v
		end
		equal(
			w.registry:register({ classId = "C", handle = {}, state = state }),
			nil,
			`invalid {label} refused`
		)
	end
	w.service:bodyLost(b.id, "Removed")
	expect(w.body(2).id ~= b.id, "IDs are not reused")
	expect(
		w.service:addConsciousness(1).id ~= w.service:addConsciousness(1).id,
		"consciousness IDs are unique"
	)
	expect(newWorld("S2").body(0).id ~= a.id, "IDs are scoped to the session")
end)

test("state survives repeated transfers", function()
	local w = newWorld()
	local a = w.body(0, { health = 41, infection = 7, ammo = { Pistol = 3 }, equipment = { "Pistol" } })
	local b = w.body(10, { health = 66, infection = 30, ammo = { Rifle = 17 }, equipment = { "Rifle" } })
	local who = w.player(a)
	who.resources.synchronization, who.resources.energy = 35, 20
	who.progression.runner = true
	local rigA, rigB = a.handle, b.handle
	for i = 1, 20 do
		local target = if i % 2 == 1 then b else a
		local result = w.service:request(who.id, w.ask(who, target))
		expect(result.ok, `transfer {i} succeeds: {result.code}`)
		equal(w.registry:bodyOf(who.id), target, "controls the target")
		w.checkOwnership(`transfer {i}`)
		w.wait(Config.possession.cooldown)
	end
	equal(#w.registry:all(), 2, "no clones")
	expect(a.handle == rigA and b.handle == rigB, "same rigs")
	expect(a.state.health == 41 and a.state.infection == 7 and a.state.ammo.Pistol == 3, "body A unchanged")
	expect(b.state.health == 66 and b.state.infection == 30 and b.state.ammo.Rifle == 17, "body B unchanged")
	expect(
		a.state.equipment[1] == "Pistol" and b.state.equipment[1] == "Rifle",
		"equipment stays with bodies"
	)
	expect(who.resources.synchronization == 35 and who.resources.energy == 20, "session resources unchanged")
	expect(who.progression.runner, "progression unchanged")
	equal(w.aiStarts[a.id], 1 + 10, "A resumes AI once per release")
end)

test("eligibility", function()
	local w = newWorld()
	local start = w.body(0)
	local who = w.player(start)
	local function try(target: any, code: string, overrides: any?)
		w.wait(10)
		rejected(w, w.service:request(who.id, w.ask(who, target, overrides)), code)
	end
	try(w.body(100.01), "OutOfRange")
	try(w.body(0 / 0), "OutOfRange")
	try(w.body(5, { occluded = true }), "Obstructed")
	try(w.body(5, { unavailable = "Disabled" }), "TargetUnavailable")
	try(w.body(5, { classId = "Forbidden" }), "ClassNotPermitted")
	try(start, "TargetIsSource")
	try({ id = "S:B999" }, "TargetNotFound")
	local other = w.body(5)
	w.player(other)
	try(other, "TargetOccupied")
	local dead = w.body(5)
	w.service:bodyLost(dead.id, "Dead")
	try(dead, "TargetUnavailable")
	local broken = w.body(5)
	broken.handle.ready = false
	try(broken, "TargetUnavailable")
	try(w.body(5), "SessionMismatch", { sessionId = "Other" })
	try(w.body(5), "SourceMismatch", { sourceBodyId = other.id })
	start.handle.ready = false
	try(w.body(5), "SourceUnavailable")
	start.handle.ready = true
	w.wait(10)
	expect(w.service:request(who.id, w.ask(who, w.body(100))).ok, "exactly 100 studs is allowed")
end)

test("cooldown", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	rejected(w, w.service:request(who.id, w.ask(who, w.body(500))), "OutOfRange")
	expect(w.service:request(who.id, w.ask(who, b)).ok, "a rejection starts no cooldown")
	w.wait(5.9)
	rejected(w, w.service:request(who.id, w.ask(who, a)), "OnCooldown")
	expect(w.events[#w.events].cooldownRemaining > 0, "remaining cooldown reported")
	w.wait(0.1)
	expect(w.service:request(who.id, w.ask(who, a)).ok, "allowed when cooldown ends")
end)

test("malformed, replayed and excessive requests", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	local bad: { any } = {
		"text",
		{},
		w.ask(who, b, { requestId = 0 / 0 }),
		w.ask(who, b, { requestId = math.huge }),
		w.ask(who, b, { requestId = 1.5 }),
		w.ask(who, b, { requestId = -1 }),
		w.ask(who, b, { requestId = "9" }),
		w.ask(who, b, { targetBodyId = {} }),
		w.ask(who, b, { targetBodyId = string.rep("x", 200) }),
	}
	rejected(w, w.service:request(who.id, nil), "InvalidRequest")
	for _, payload in bad do
		w.wait(1)
		rejected(w, w.service:request(who.id, payload), "InvalidRequest")
	end
	w.wait(10)
	local request = w.ask(who, b)
	expect(w.service:request(who.id, request).ok, "valid request")
	w.wait(10)
	rejected(w, w.service:request(who.id, request), "StaleRequest")
	rejected(w, w.service:request(who.id, w.ask(who, a, { requestId = 1 })), "StaleRequest")

	w.wait(100)
	local events = #w.events
	for _ = 1, Config.possession.requestBurst do
		expect(w.service:request(who.id, {}).code ~= "RateLimited", "burst allowed")
	end
	rejected(w, w.service:request(who.id, w.ask(who, a)), "RateLimited")
	equal(#w.events, events + Config.possession.requestBurst, "rate-limited requests get no reply")
	equal(w.service:request("S:C99", request).code, "SessionClosed", "unknown sender")
end)

test("two players contend for one body", function()
	local w = newWorld()
	local first, second = w.player(w.body(0)), w.player(w.body(1))
	local target = w.body(2)
	local t1 = w.service:begin(first.id, w.ask(first, target))
	local t2 = w.service:begin(second.id, w.ask(second, target))
	expect(t1.ok and t2.ok, "both pass the first validation")
	expect(w.service:commit(t2.transferId).ok, "first commit wins")
	rejected(w, w.service:commit(t1.transferId), "TargetOccupied")
	equal(w.registry:bodyOf(second.id), target, "winner keeps the body")
end)

test("pending transfers go stale", function()
	local w = newWorld()
	local a, target = w.body(0), w.body(2)
	local who = w.player(a)
	local function begin(): string
		w.wait(10)
		local result = w.service:begin(who.id, w.ask(who, target))
		expect(result.ok, "begin")
		return result.transferId
	end

	local id = begin()
	rejected(w, w.service:begin(who.id, w.ask(who, target)), "TransferInProgress")
	target.handle.x = 500
	rejected(w, w.service:commit(id), "OutOfRange")
	rejected(w, w.service:commit(id), "UnknownTransfer")
	target.handle.x = 2

	id = begin()
	w.wait(Config.possession.pendingTimeout + 0.1)
	rejected(w, w.service:commit(id), "TransferExpired")

	id = begin()
	w.wait(Config.possession.pendingTimeout + 0.1)
	local again = w.service:begin(who.id, w.ask(who, target))
	expect(again.ok, "an expired transfer does not block a new one")
	rejected(w, w.service:commit(id), "UnknownTransfer")

	-- The target was used and released in between: same place, different generation.
	local visitor = w.service:addConsciousness(2)
	expect(w.service:embody(visitor.id, target.id), "visitor takes the target")
	w.service:removeConsciousness(visitor.id)
	rejected(w, w.service:commit(again.transferId), "TargetChanged")

	id = begin()
	w.service:bodyLost(target.id, "Dead")
	rejected(w, w.service:commit(id), "TargetUnavailable")

	target = w.body(3)
	id = begin()
	w.service:bodyLost(target.id, "Removed")
	rejected(w, w.service:commit(id), "TargetNotFound")

	target = w.body(3)
	id = begin()
	w.service:bodyLost(a.id, "Dead")
	equal(who.phase, "Emergency", "source death ends control")
	equal(w.events[#w.events].type, "EmergencyStarted", "client is told")
	rejected(w, w.service:commit(id), "UnknownTransfer")
	w.wait(10)
	rejected(w, w.service:request(who.id, w.ask(who, target)), "EmergencyActive")
	expect(target.controller.kind == "AI", "target untouched")
end)

test("failed engine step rolls back", function()
	local failures: { [string]: (any) -> () } = {
		["before assignment"] = function()
			error("refused")
		end,
		["yields"] = function()
			coroutine.yield()
		end,
	}
	for label, fail in failures do
		local w = newWorld()
		local a, b = w.body(0, { health = 33 }), w.body(1, { health = 44 })
		local who = w.player(a)
		w.onAttach = function(id, body)
			if body == b then
				w.character[id] = b.handle -- partial change that rollback must undo
				w.owner[b.handle] = id
				fail(body)
			end
		end
		rejected(w, w.service:request(who.id, w.ask(who, b)), "TransferFailed")
		equal(w.registry:bodyOf(who.id), a, `{label}: original host kept`)
		equal(w.events[#w.events].bodyId, a.id, `{label}: client told the original body`)
		expect(who.phase == "Active" and a.state.health == 33 and b.state.health == 44, `{label}: state kept`)
		expect(w.handoff:isCurrent(b.handle.lease), `{label}: target AI resumes`)
		w.onAttach = nil
		expect(w.service:request(who.id, w.ask(who, b)).ok, `{label}: retry works, no cooldown charged`)
		w.checkOwnership(`{label}: retry`)
	end
end)

test("bodies lost during the engine step", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	w.onAttach = function(_, body)
		if body == b then
			w.service:bodyLost(b.id, "Dead")
		end
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "target death fails the transfer")
	equal(w.registry:bodyOf(who.id), a, "returns to the source")
	equal(b.controller.kind, "Unavailable", "dead target stays unavailable")

	w = newWorld()
	a, b = w.body(0), w.body(1)
	who = w.player(a)
	w.onAttach = function(_, body)
		if body == b then
			w.service:bodyLost(a.id, "Dead")
			error("refused")
		end
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "both sides fail")
	equal(who.phase, "Emergency", "no body is invented")
	equal(w.registry:bodyOf(who.id), nil, "no control remains")
end)

-- Every engine call fails for a while: nobody may be left half in control.
local function brokenEngine(): (any, any, any, any)
	local w = newWorld()
	local a, b = w.body(0, { health = 33 }), w.body(1, { health = 44 })
	local who = w.player(a)
	w.onAttach = function(id, body)
		if body == b then
			w.character[id] = b.handle -- partial change before the failure
			w.owner[b.handle] = id
		end
		error("engine is broken")
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "rollback also fails")
	return w, a, b, who
end

test("failed rollback leaves nothing half owned", function()
	local w, a, b, who = brokenEngine()
	equal(who.phase, "Faulted", "faulted")
	equal(w.registry:bodyOf(who.id), nil, "no body is controlled")
	equal(w.character[who.id], nil, "no character is assigned")
	expect(a.controller.kind == "AI" and b.controller.kind == "AI", "both bodies return to AI")
	expect(w.handoff:isCurrent(a.handle.lease) and w.handoff:isCurrent(b.handle.lease), "AI resumes")
	expect(a.state.health == 33 and b.state.health == 44, "state kept")
	w.checkOwnership("faulted")
	equal(w.service:request(who.id, w.ask(who, b)).code, "NotEmbodied", "no transfer while faulted")

	w.onAttach = nil
	w.service:reconcile()
	equal(who.phase, "Active", "recovered")
	equal(w.registry:bodyOf(who.id), a, "original host restored")
	equal(w.events[#w.events].type, "ControlGranted", "client is told")
	w.checkOwnership("recovered")
	expect(w.service:request(who.id, w.ask(who, b)).ok, "possession works again")
end)

test("recovery is bounded", function()
	local w, a, _, who = brokenEngine()
	local attempts = 0
	w.onAttach = function()
		attempts += 1
		error("still broken")
	end
	for _ = 1, 10 do
		w.service:reconcile()
	end
	equal(attempts, Config.possession.recoveryAttempts, "attempts are limited")
	expect(who.phase == "Failed" and a.controller.kind == "AI", "then the run ends")
	equal(w.events[#w.events].failure.cause, "LinkLost", "with its own cause")
	w.checkOwnership("gave up")
end)

test("a body whose physics cannot be returned is disabled until it can", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	w.onAttach = function(id, body)
		if body == b then
			w.owner[b.handle] = id
			error("refused")
		end
	end
	w.onDetach = function(body)
		if body == b then
			error("cannot detach")
		end
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "fails")
	equal(w.registry:bodyOf(who.id), a, "original host kept")
	equal(b.controller.kind, "Unavailable", "stranded body is disabled")
	expect(not w.handoff:isCurrent(b.handle.lease), "no AI fights the client")
	w.wait(10)
	equal(w.service:request(who.id, w.ask(who, b)).code, "TargetUnavailable", "cannot be possessed")
	w.onAttach, w.onDetach = nil, nil
	w.service:reconcile()
	equal(b.controller.kind, "AI", "returned to AI")
	expect(w.handoff:isCurrent(b.handle.lease), "AI resumes")
	w.checkOwnership("after reconcile")
end)

test("queries are read-only, filtered and limited", function()
	local w = newWorld()
	local a = w.body(0)
	local who = w.player(a)
	local near = w.body(5, { health = 50, infection = 20, ammo = { Pistol = 4 } })
	w.body(500)
	w.body(5, { occluded = true })
	w.body(5, { unavailable = "Disabled" })
	w.player(w.body(6))
	local revision = who.revision
	expect(w.service:query(who.id, { kind = "Targets", queryId = 1 }).ok, "targets")
	local event = w.events[#w.events]
	equal(event.type, "Targets", "reply")
	equal(#event.targets, 1, "only the eligible host")
	expect(event.targets[1].bodyId == near.id and event.targets[1].ammo.Pistol == 4, "summary")
	event.targets[1].ammo.Pistol = 99
	equal(near.state.ammo.Pistol, 4, "summaries are copies")

	w.service:query(who.id, { kind = "Sync", queryId = 2 })
	local snapshot = w.events[#w.events]
	expect(snapshot.type == "Snapshot" and snapshot.bodyId == a.id and snapshot.phase == "Active", "snapshot")
	equal(who.revision, revision, "queries do not advance the revision")
	equal(who.pendingTransferId, nil, "queries start nothing")

	local events = #w.events
	equal(w.service:query(who.id, { kind = "Other", queryId = 3 }).code, "InvalidRequest", "kind")
	equal(w.service:query(who.id, "x").code, "InvalidRequest", "shape")
	equal(#w.events, events, "invalid queries get no reply")
	for _ = 1, Config.possession.queryBurst do
		w.service:query(who.id, { kind = "Sync", queryId = 4 })
	end
	equal(w.service:query(who.id, { kind = "Sync", queryId = 5 }).code, "RateLimited", "limited")
	expect(w.service:request(who.id, w.ask(who, near)).ok, "queries do not spend request tokens")
	w.service:query("S:C99", { kind = "Sync", queryId = 6 })
end)

test("stale AI callbacks", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	local old = b.handle.lease
	local ran = 0
	local function step()
		ran += 1
	end
	expect(w.handoff:run(old, step), "AI acts on its own body")
	expect(w.service:request(who.id, w.ask(who, b)).ok, "possess b")
	expect(not w.handoff:run(old, step), "old lease cannot act on a possessed body")
	equal(w.aiStops[b.id], 1, "AI told to stop once")
	w.wait(10)
	expect(w.service:request(who.id, w.ask(who, a)).ok, "return to a")
	expect(not w.handoff:run(old, step), "old lease stays dead after release")
	expect(w.handoff:run(b.handle.lease, step), "new lease works")
	equal(w.handoff:grant(b.id), b.handle.lease, "granting twice does not restart AI")
	-- Ownership changed without a revoke: the generation alone must invalidate the lease.
	local current = b.handle.lease
	w.registry:assignPlayer(b.id, "Visitor")
	w.registry:releasePlayer(b.id)
	expect(not w.handoff:run(current, step), "generation change invalidates the lease")
	equal(ran, 2, "only valid steps ran")
end)

test("leaving and closing", function()
	local w = newWorld()
	local a = w.body(0, { health = 12 })
	local who = w.player(a)
	w.service:removeConsciousness(who.id)
	expect(a.controller.kind == "AI" and a.state.health == 12, "body returns to AI unchanged")
	w.checkOwnership("after leaving")
	local other = w.player(a)
	local lease = w.body(3).handle.lease
	w.service:close()
	equal(#w.registry:all(), 0, "registry is empty")
	expect(not w.handoff:isCurrent(lease), "leases are dropped")
	equal(w.service:request(other.id, {}).code, "SessionClosed", "requests refused")
	equal(w.service:addBody({} :: any), nil, "no new bodies")
end)

test("events are ordered per player", function()
	local w = newWorld()
	local a, b = w.body(0), w.body(1)
	local who = w.player(a)
	w.service:request(who.id, w.ask(who, b))
	w.service:request(who.id, w.ask(who, a))
	for index, event in w.events do
		equal(event.revision, index, "revision increases by one")
		equal(event.sessionId, "S", "session ID included")
	end
	local committed = w.events[2]
	expect(
		committed.type == "TransferCommitted"
			and committed.bodyId == b.id
			and committed.previousBodyId == a.id,
		"commit event names both bodies"
	)
end)

print(`possession.spec: {tests} simulated tests, {World.checks} checks passed`)
