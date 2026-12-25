-- Simulated tests of the client logic. Network, camera, input and rendering are doubles.
local CameraTransition = require("../src/client/Core/CameraTransition")
local Config = require("../src/shared/Config")
local HudModel = require("../src/client/Core/HudModel")
local Layout = require("../src/client/Core/Layout")
local Locomotion = require("../src/client/Core/Locomotion")
local PossessionClient = require("../src/client/Core/PossessionClient")
local Targeting = require("../src/client/Core/Targeting")
local World = require("./World")

local tests = 0
local expect, equal = World.expect, World.equal

local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

-- A client with hand-written server messages.
local function lone(): any
	local rig: any = { time = 100, requests = {}, queries = {}, restarts = {}, notes = {} }
	rig.client = PossessionClient.new({
		settings = Config.control,
		now = function()
			return rig.time
		end,
		sendRequest = function(payload)
			table.insert(rig.requests, payload)
		end,
		sendQuery = function(payload)
			table.insert(rig.queries, payload)
		end,
		sendRestart = function(payload)
			table.insert(rig.restarts, payload)
		end,
		notify = function(note)
			table.insert(rig.notes, note)
		end,
	})
	function rig.body(id: string): any
		return {
			bodyId = id,
			classId = "Soldier",
			health = 97,
			maxHealth = 150,
			infection = 12,
			equipment = { "AssaultRifle" },
			ammo = { AssaultRifle = 17 },
		}
	end
	function rig.event(kind: string, revision: number, id: string?, extra: any?): any
		local event: any = {
			type = kind,
			sessionId = "S",
			revision = revision,
			phase = if id then "Active" else "Disembodied",
			bodyId = id,
			body = if id then rig.body(id) else nil,
			cooldownRemaining = 0,
		}
		for key, value in extra or {} do
			event[key] = value
		end
		return event
	end
	function rig.wait(seconds: number)
		rig.time += seconds
	end
	function rig.count(kind: string): number
		local count = 0
		for _, note in rig.notes do
			if note.kind == kind then
				count += 1
			end
		end
		return count
	end
	return rig
end

local function embodied(): any
	local rig = lone()
	rig.client:start()
	rig.client:handle(rig.event("ControlGranted", 1, "A"))
	return rig
end

-- A client wired to the real server logic. Messages wait in queues until delivered.
local function linked(): any
	local w = World.new()
	local host = w.body(0)
	local who = w.service:addConsciousness(1)
	local link: any = { w = w, who = who, host = host, up = {}, down = {}, notes = {} }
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
		sendRestart = function() end,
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
			if message then
				if message[1] == "request" then
					w.service:request(who.id, message[2])
				else
					w.service:query(who.id, message[2])
				end
			end
			local event = table.remove(link.down, 1)
			if event then
				link.client:handle(event)
			end
		end
	end
	function link.tick(seconds: number)
		w.wait(seconds)
		local body = w.registry:bodyOf(who.id)
		link.client:update(if body and w.character[who.id] == body.handle then body.id else nil)
		link.flush()
	end
	function link.controls(): string?
		local body = link.client.state.body
		return if body then body.bodyId else nil
	end
	-- Open targeting, treat every approved host as visible, confirm.
	function link.possess(id: string)
		link.client:press()
		link.flush()
		link.client:setCandidates({ id })
		link.client:press()
		link.flush()
	end
	return link
end

test("initial sync, retry and late embodiment", function()
	local link = linked()
	link.client:start()
	link.up = {} -- the first query is lost
	equal(link.client.state.phase, "Syncing", "waiting")
	link.tick(Config.control.syncRetry)
	equal(link.client.state.phase, "Disembodied", "snapshot before the rig exists")
	link.w.service:embody(link.who.id, link.host.id)
	link.down = {} -- ControlGranted is missed
	link.tick(Config.control.idleSyncRetry)
	equal(link.controls(), link.host.id, "recovered by sync")
	equal(link.client.state.phase, "Active", "active")
end)

test("stale, duplicate and out-of-order events", function()
	local rig = embodied()
	local newer = rig.event("TransferCommitted", 3, "C")
	rig.client:handle(newer)
	equal(rig.queries[#rig.queries].kind, "Sync", "a gap in revisions triggers a sync")
	local changes = rig.count("controlChanged")
	rig.client:handle(rig.event("TransferCommitted", 2, "B"))
	rig.client:handle(newer)
	rig.client:handle(rig.event("Snapshot", 2, "B"))
	equal(rig.client.state.body.bodyId, "C", "older and repeated events are ignored")
	equal(rig.count("controlChanged"), changes, "no repeated camera changes")
	for _, bad in { "x" :: any, {}, { type = "ControlLost", sessionId = "S" } } do
		rig.client:handle(bad)
	end
	rig.client:handle(rig.event("ControlLost", 9, nil, { sessionId = "Old" }))
	equal(rig.client.state.body.bodyId, "C", "another session's event is not applied")
	rig.client:handle(rig.event("Snapshot", 1, "Z", { sessionId = "New" }))
	equal(rig.client.state.body.bodyId, "Z", "a snapshot adopts a new session")
end)

test("one request at a time, timeout and resynchronize", function()
	local rig = embodied()
	local client = rig.client
	expect(client:requestTarget("B"), "sent")
	expect(not client:requestTarget("C"), "second request refused")
	client:press()
	equal(#rig.requests, 1, "only one request in flight")
	expect(not client.state.targeting.open, "no targeting while pending")
	rig.wait(Config.control.requestTimeout + 0.1)
	client:update("A")
	equal(client.state.pending, nil, "input is released")
	equal(client.state.notice.code, "Timeout", "player is told")
	equal(rig.count("transferFailed"), 1, "camera is restored")
	equal(rig.queries[#rig.queries].kind, "Sync", "resynchronizes")
	expect(client:requestTarget("C"), "can try again")
	expect(rig.requests[2].requestId > rig.requests[1].requestId, "request IDs increase")
	-- The late answer to the first request must not end the second one.
	client:handle(rig.event("TransferRejected", 2, "A", { requestId = 1, code = "OutOfRange" }))
	expect(client.state.pending, "still waiting for the second answer")
	client:handle(rig.event("TransferCommitted", 3, "C", { requestId = 2, cooldownRemaining = 6 }))
	equal(client.state.pending, nil, "committed")
	equal(client.state.body.bodyId, "C", "new body")
	expect(client:cooldownRemaining() == 6 and not client:requestTarget("A"), "cooldown respected")
end)

test("request sequence follows the server", function()
	local rig = embodied()
	rig.client:handle(rig.event("Snapshot", 1, "A", { lastRequestId = 40 }))
	rig.client:requestTarget("B")
	equal(rig.requests[1].requestId, 41, "continues after the server's last ID")
	rig.client:handle(rig.event("TransferRejected", 2, "A", { requestId = 41, code = "StaleRequest" }))
	equal(rig.queries[#rig.queries].kind, "Sync", "a stale sequence triggers a sync")
	rig.client:requestTarget("B")
	rig.client:handle(rig.event("Snapshot", 2, "A", { lastRequestId = 42 }))
	equal(rig.client.state.pending, nil, "a snapshot that covers the request clears it")
end)

test("character mismatch triggers a sync", function()
	local rig = embodied()
	local queries = #rig.queries
	rig.client:update(nil)
	equal(#rig.queries, queries, "brief replication delay is tolerated")
	rig.wait(Config.control.mismatchGrace + 0.1)
	rig.client:update("Old")
	equal(#rig.queries, queries + 1, "persistent mismatch resyncs")
end)

test("targeting", function()
	local rig = embodied()
	local client = rig.client
	client:press()
	local query = rig.queries[#rig.queries]
	equal(query.kind, "Targets", "asks the server")
	local function reply(id: number, targets: { string }, extra: any?)
		local list = {}
		for _, target in targets do
			table.insert(list, rig.body(target))
		end
		local event = rig.event("Targets", 1, "A", { queryId = id, targets = list })
		for key, value in extra or {} do
			event[key] = value
		end
		client:handle(event)
	end
	client:setCandidates({ "B" })
	equal(client.state.targeting.selectedId, nil, "nothing is selectable before the server answers")
	reply(query.queryId, { "B", "C" })
	client:setCandidates({ "X", "C", "B" })
	equal(#client.state.targeting.order, 2, "only approved hosts are candidates")
	equal(client.state.targeting.selectedId, "C", "best visible first")
	client:setCandidates({ "B", "C" })
	equal(client.state.targeting.selectedId, "B", "follows the aim")
	client:cycle()
	equal(client.state.targeting.selectedId, "C", "cycles")
	client:setCandidates({ "B", "C" })
	equal(client.state.targeting.selectedId, "C", "cycled choice sticks")
	client:setCandidates({ "B" })
	equal(client.state.targeting.selectedId, "B", "moves on when the choice is hidden")

	rig.wait(Config.control.targetRefresh)
	client:update("A")
	local second = rig.queries[#rig.queries]
	expect(second.kind == "Targets" and second.queryId > query.queryId, "refreshes while open")
	reply(second.queryId, {})
	reply(query.queryId, { "B" })
	client:setCandidates({ "B" })
	equal(client.state.targeting.selectedId, nil, "an older reply cannot restore a target")
	client:press()
	equal(client.state.notice.code, "NoTarget", "unavailable feedback")
	equal(#rig.requests, 0, "nothing sent")

	rig.wait(Config.control.targetingTimeout + 0.1)
	client:update("A")
	expect(not client.state.targeting.open, "targeting expires")
	reply(second.queryId + 1, { "B" })
	expect(not client.state.targeting.open, "a late reply does not reopen it")

	client:handle(rig.event("TransferCommitted", 2, "B", { cooldownRemaining = 6 }))
	local queries = #rig.queries
	client:press()
	expect(not client.state.targeting.open and client.state.notice.code == "OnCooldown", "cooldown feedback")
	equal(#rig.queries, queries, "no traffic during cooldown")
end)

test("end to end: success, rejection, cooldown", function()
	local link = linked()
	local w = link.w
	local other = w.body(5)
	link.client:start()
	w.service:embody(link.who.id, link.host.id)
	link.flush()

	link.possess(other.id)
	equal(link.controls(), other.id, "possessed")
	equal(w.character[link.who.id], other.handle, "server agrees")
	expect(link.client:cooldownRemaining() > 5, "cooldown from server")

	link.tick(Config.possession.cooldown)
	link.client:press()
	link.flush()
	link.client:setCandidates({ link.host.id })
	link.host.handle.x = 500 -- leaves range after being offered
	link.client:press()
	link.flush()
	equal(link.controls(), other.id, "keeps the current body")
	equal(link.client.state.notice.code, "OutOfRange", "reason shown")
	equal(link.client.state.pending, nil, "input free")
end)

test("end to end: lost response and failed rollback", function()
	local link = linked()
	local w = link.w
	local other = w.body(5)
	link.client:start()
	w.service:embody(link.who.id, link.host.id)
	link.flush()

	link.client:requestTarget(other.id)
	local message = table.remove(link.up, 1)
	w.service:request(link.who.id, message[2])
	link.down = {} -- the answer never arrives
	link.tick(Config.control.requestTimeout + 0.1)
	equal(link.controls(), other.id, "sync reveals the committed transfer")
	equal(link.client.state.pending, nil, "input free")

	link.tick(Config.possession.cooldown)
	w.onAttach = function()
		error("engine is broken")
	end
	link.possess(link.host.id)
	equal(link.client.state.phase, "Faulted", "client knows control is lost")
	equal(link.controls(), nil, "no body shown as controlled")
	equal(link.client.state.pending, nil, "input not locked")
	w.onAttach = nil
	w.service:reconcile()
	link.flush()
	equal(link.client.state.phase, "Active", "recovered")
	equal(link.controls(), other.id, "same host restored")
	link.possess(link.host.id)
	equal(link.controls(), link.host.id, "possession works again")
end)

test("camera transition lifecycle", function()
	local settings = Config.control
	local camera = CameraTransition.new(settings)
	equal(camera:update(0, true).action, "none", "idle")
	camera:hold(0)
	equal(camera:update(1, false).action, "hold", "holds while waiting")
	equal(camera:update(settings.maxCameraHold + 0.1, false).action, "abort", "cannot stay held")
	camera:hold(0)
	camera:blendTo("B", 1, false)
	equal(camera:update(1.5, false).action, "hold", "waits for the rig")
	equal(camera:update(2, true).action, "blend", "blends")
	local middle = camera:update(2 + settings.transitionDuration / 2, true)
	expect(math.abs(middle.alpha - 0.5) < 1e-6, "eased midpoint")
	equal(camera:update(2 + settings.transitionDuration, true).action, "finish", "finishes")
	equal(camera.mode, "idle", "released")
	camera:blendTo("C", 0, false)
	equal(camera:update(settings.transitionWait + 0.1, false).action, "abort", "missing rig")
	camera:blendTo("C", 0, false)
	camera:update(0, true)
	equal(camera:update(0.1, false).action, "abort", "rig lost mid-way")
	camera:blendTo("C", 0, false)
	equal(camera:update(0, false, true).action, "hold", "still waits for the rig")
	equal(camera:update(0.1, true, true).action, "finish", "cuts instead of passing through a wall")
	camera:blendTo("C", 0, false)
	equal(camera:update(0, true, false).action, "blend", "clear path blends")
	equal(camera:update(0.1, true, true).action, "finish", "cuts if the path becomes blocked")
	camera:blendTo("C", 0, true)
	equal(camera:update(0, true).action, "finish", "reduced motion is instant")
	camera:hold(0)
	camera:cancel()
	equal(camera:update(0, true).action, "none", "cancelled")
end)

test("targeting order and movement clips", function()
	local function candidate(id: string, angle: number, distance: number, visible: boolean)
		return { id = id, angle = angle, distance = distance, visible = visible }
	end
	local list = {
		candidate("far", 0.1, 50, true),
		candidate("near", 0.1, 5, true),
		candidate("wide", 0.5, 5, true),
		candidate("hidden", 0, 1, false),
	}
	equal(table.concat(Targeting.rank(list), ","), "near,far,wide", "aim, then distance")
	list[3].angle = 0.13
	equal(Targeting.rank(list, "wide")[1], "wide", "current choice does not flicker")
	equal(Locomotion.choose(0, "Running").clip, "idle", "idle")
	equal(Locomotion.choose(8, "Running").clip, "walk", "walk")
	equal(Locomotion.choose(16, "Running").clip, "run", "run")
	equal(Locomotion.choose(16, "Freefall").clip, "fall", "fall")
end)

test("HUD text", function()
	local rig = embodied()
	local client = rig.client
	local function model(touch: boolean?): any
		return HudModel.build(client.state, client:cooldownRemaining(), nil, touch == true)
	end
	local view = model()
	equal(view.host.title, "Soldier", "class")
	equal(view.host.health, "HP 97 / 150", "health")
	equal(view.host.infection, "Infection 12%", "infection")
	equal(view.host.equipment, "Assault Rifle  17", "equipment and ammo")
	equal(view.possess.state, "ready", "ready")
	local live: any = {
		health = 20,
		magazine = 0,
		reserve = 9,
		reloadFraction = 0,
		canSwitch = false,
		weapon = "Pistol",
		hurt = true,
		spreadDegrees = 1,
	}
	local hurt = HudModel.build(client.state, 0, live, false)
	expect(hurt.host.critical and hurt.hurt, "live health, critical")
	expect(hurt.weapon.ammo == "0 / 9" and hurt.weapon.status == "RELOAD", "weapon panel")
	equal(model(true).hint, "", "no key hints on touch")
	client:handle(rig.event("TransferCommitted", 2, "B", { cooldownRemaining = 6 }))
	equal(model().possess.label, "6.0s", "cooldown")
	client:handle(rig.event("ControlLost", 3, nil, { code = "Dead" }))
	view = model()
	expect(view.host == nil and view.possess.state == "unavailable", "control lost")
	equal(view.notice, "Host lost", "reason")
end)

test("first body loading is not reported as lost", function()
	local rig = lone()
	rig.client:start()
	rig.client:handle(rig.event("Snapshot", 0, nil, { lastRequestId = 0 }))
	equal(HudModel.build(rig.client.state, 0, nil, false).notice, "Preparing host", "loading")
end)

test("HUD layout keeps clear of itself and the default touch controls", function()
	local function overlap(a: any, b: any): boolean
		return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
	end
	local desktopNames =
		{ "objective", "host", "equipment", "target", "notice", "possess", "cycle", "cancel" }
	local touchNames = table.clone(desktopNames)
	for _, name in { "fire", "reload", "switch" } do
		table.insert(touchNames, name)
	end
	for _, size in { { 640, 360 }, { 720, 400 }, { 844, 390 }, { 1280, 720 }, { 1920, 1080 } } do
		for _, touch in { true, false } do
			local layout: any = Layout.compute(size[1], size[2], touch)
			local label = `{size[1]}x{size[2]} {if touch then "touch" else "desktop"}`
			local names = if touch then touchNames else desktopNames
			local centre = { x = size[1] / 2 - 12, y = size[2] / 2 - 12, w = 24, h = 24 }
			for i, name in names do
				expect(not overlap(layout[name], centre), `{label}: {name} clear of the crosshair`)
				local rect = layout[name]
				expect(
					rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= size[1] and rect.y + rect.h <= size[2],
					`{label}: {name} on screen`
				)
				for j = i + 1, #names do
					expect(not overlap(rect, layout[names[j]]), `{label}: {name} / {names[j]}`)
				end
				if touch then
					for _, zone in Layout.reserved(size[1], size[2]) do
						expect(not overlap(rect, zone), `{label}: {name} clear of default controls`)
					end
				end
			end
			expect(
				layout.possess.w >= 48 and layout.cycle.w >= 48 and layout.cancel.w >= 48,
				`{label}: touch size`
			)
			if touch then
				expect(
					layout.fire.w >= 56 and layout.reload.w >= 48 and layout.switch.w >= 48,
					`{label}: fire size`
				)
			end
		end
	end
end)

print(`client.spec: {tests} simulated tests, {World.checks} checks passed`)
