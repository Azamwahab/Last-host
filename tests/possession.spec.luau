-- Simulated tests: the engine is a test double. Passing here says nothing about real
-- Player.Character, physics or network ownership behavior.
local AIHandoff = require("../src/server/Core/AIHandoff")
local Config = require("../src/shared/Config")
local HostRegistry = require("../src/server/Core/HostRegistry")
local PossessionProtocol = require("../src/shared/PossessionProtocol")
local PossessionService = require("../src/server/Core/PossessionService")

local checks, tests = 0, 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end
local function equal(actual: any, expected: any, label: string)
	expect(actual == expected, `{label} (expected {expected}, got {actual})`)
end

local knownCodes = {}
for _, code in PossessionProtocol.rejectionCodes do
	knownCodes[code] = true
end

local function newWorld(sessionId: string?)
	local world: any = {
		time = 1000,
		events = {},
		logs = {},
		character = {}, -- consciousnessId -> rig, like Player.Character
		owner = {}, -- rig -> consciousnessId, like network ownership
		aiStarts = {},
		aiStops = {},
		requestId = {},
		onAttach = nil,
	}
	local registry = HostRegistry.new(sessionId or "S")
	world.registry = registry
	world.handoff = AIHandoff.new(registry, {
		start = function(body, lease)
			world.aiStarts[body.id] = (world.aiStarts[body.id] or 0) + 1
			body.handle.lease = lease
		end,
		stop = function(body)
			world.aiStops[body.id] = (world.aiStops[body.id] or 0) + 1
		end,
	}, function(message)
		table.insert(world.logs, message)
	end)
	world.service = PossessionService.new({
		registry = registry,
		handoff = world.handoff,
		engine = {
			isReady = function(body)
				return body.handle.ready
			end,
			distance = function(a, b)
				return if a.handle.x and b.handle.x then math.abs(a.handle.x - b.handle.x) else nil
			end,
			hasLineOfSight = function(_, target)
				return not target.handle.occluded
			end,
			attach = function(id, body)
				if world.onAttach then
					world.onAttach(id, body)
				end
				world.character[id] = body.handle
				world.owner[body.handle] = id
			end,
			detach = function(body)
				world.owner[body.handle] = nil
			end,
		},
		settings = Config.possession,
		isClassPermitted = function(classId)
			return classId ~= "Forbidden"
		end,
		now = function()
			return world.time
		end,
		emit = function(id, event)
			event.to = id
			table.insert(world.events, event)
		end,
		log = function(message)
			table.insert(world.logs, message)
		end,
	})

	function world.body(x: number, options: any?): any
		local o = options or {}
		return assert(world.service:addBody({
			classId = o.classId or "Civilian",
			handle = { x = x, ready = true, occluded = o.occluded },
			state = {
				health = o.health or 80,
				maxHealth = 80,
				infection = o.infection or 0,
				ammo = o.ammo or {},
				equipment = o.equipment or {},
			},
			unavailableReason = o.unavailable,
		}))
	end
	function world.player(body: any): any
		local who = world.service:addConsciousness(1)
		assert(world.service:embody(who.id, body.id), "embody")
		return who
	end
	function world.ask(who: any, target: any, overrides: any?): any
		world.requestId[who.id] = (world.requestId[who.id] or 0) + 1
		local source = registry:bodyOf(who.id)
		local request: any = {
			requestId = world.requestId[who.id],
			sessionId = registry.sessionId,
			sourceBodyId = if source then source.id else "none",
			targetBodyId = target.id,
		}
		for key, value in overrides or {} do
			request[key] = value
		end
		return request
	end
	function world.wait(seconds: number)
		world.time += seconds
	end
	-- One controller per body, one body per consciousness, engine agrees with the registry.
	function world.checkOwnership(label: string)
		local seen = {}
		for _, body in registry:all() do
			if body.controller.kind == "Player" then
				local id = body.controller.consciousnessId
				expect(not seen[id], `{label}: consciousness controls one body`)
				seen[id] = true
				equal(registry:bodyOf(id), body, `{label}: ownership index`)
				equal(world.character[id], body.handle, `{label}: character matches`)
				equal(world.owner[body.handle], id, `{label}: physics owner matches`)
				expect(not world.handoff:isCurrent(body.handle.lease or {}), `{label}: no AI on player body`)
			else
				equal(world.owner[body.handle], nil, `{label}: free body has no client owner`)
			end
		end
	end
	return world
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
		equal(w.registry:register({ classId = "C", handle = {}, state = state }), nil, `invalid {label} refused`)
	end
	w.service:bodyLost(b.id, "Removed")
	expect(w.body(2).id ~= b.id, "IDs are not reused")
	expect(w.service:addConsciousness(1).id ~= w.service:addConsciousness(1).id, "consciousness IDs are unique")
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
	expect(a.state.equipment[1] == "Pistol" and b.state.equipment[1] == "Rifle", "equipment stays with bodies")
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
	equal(who.phase, "Disembodied", "source death ends control")
	equal(w.events[#w.events].type, "ControlLost", "client is told")
	rejected(w, w.service:commit(id), "UnknownTransfer")
	w.wait(10)
	rejected(w, w.service:request(who.id, w.ask(who, target)), "NotEmbodied")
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
	equal(who.phase, "Disembodied", "no body is invented")
	equal(w.registry:bodyOf(who.id), nil, "no control remains")

	w = newWorld()
	a, b = w.body(0), w.body(1)
	who = w.player(a)
	w.onAttach = function()
		error("engine is broken")
	end
	equal(w.service:request(who.id, w.ask(who, b)).code, "TransferFailed", "rollback also fails")
	equal(who.phase, "Faulted", "transfers freeze")
	expect(w.registry:bodyOf(who.id) == a and b.controller.kind == "AI", "ownership is still exclusive")
	w.onAttach = nil
	equal(w.service:request(who.id, w.ask(who, b)).code, "NotEmbodied", "faulted player cannot transfer")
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
		committed.type == "TransferCommitted" and committed.bodyId == b.id and committed.previousBodyId == a.id,
		"commit event names both bodies"
	)
end)

print(`possession.spec: {tests} simulated tests, {checks} checks passed`)
