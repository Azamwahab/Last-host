-- Simulated tests of combat. Rays, rigs, network and input are doubles.
local AssetBudget = require("../src/client/Core/AssetBudget")
local CombatClient = require("../src/client/Core/CombatClient")
local CombatProtocol = require("../src/shared/CombatProtocol")
local Config = require("../src/shared/Config")
local ConfigValidator = require("../src/shared/ConfigValidator")
local HudModel = require("../src/client/Core/HudModel")
local PossessionClient = require("../src/client/Core/PossessionClient")
local Recoil = require("../src/client/Core/Recoil")
local World = require("./World")

local tests = 0
local expect, equal = World.expect, World.equal
local weapons = Config.weapons

local function test(name: string, run: () -> ())
	local ok, err = pcall(run)
	assert(ok, `{name}: {err}`)
	tests += 1
end

local function near(actual: number, expected: number, label: string)
	expect(math.abs(actual - expected) < 1e-6, `{label} (expected {expected}, got {actual})`)
end

-- One player in an officer at x = 0 and an infected target at x = 10.
local function duel(): (any, any, any, any)
	local w = World.new()
	local officer = w.officer(0)
	local who = w.player(officer)
	local walker = w.walker(10)
	return w, who, officer, walker
end

local function code(result: any): string?
	return result.code
end

test("weapon configuration", function()
	equal(#ConfigValidator.validate(Config), 0, "shipped config is valid")
	equal(weapons.Pistol.magazine, 12, "pistol")
	equal(weapons.AssaultRifle.magazine, 30, "rifle")
	equal(weapons.Shotgun.magazine, 6, "shotgun")
	expect(
		weapons.AssaultRifle.automatic and not weapons.Pistol.automatic and not weapons.Shotgun.automatic,
		"modes"
	)
	local function broken(change: (any) -> ())
		local copy: any = table.clone(Config)
		copy.weapons = table.clone(Config.weapons)
		copy.combat = table.clone(Config.combat)
		change(copy)
		expect(#ConfigValidator.validate(copy) > 0, "invalid value rejected")
	end
	broken(function(c)
		c.weapons.Pistol = table.clone(c.weapons.Pistol)
		c.weapons.Pistol.magazine = 0
	end)
	broken(function(c)
		c.combat.aiHumanToInfected = 1.5
	end)
	broken(function(c)
		c.weapons.Shotgun = nil
		c.hostClasses = {
			PoliceOfficer = {
				maxHealth = 1,
				faction = "Human",
				possessable = true,
				equipment = { "Shotgun" },
			},
		}
	end)
	local known = {}
	for _, value in CombatProtocol.rejectionCodes do
		known[value] = true
	end
	for _, value in { "Transferring", "StaleController", "TooFast", "InvalidAim" } do
		expect(known[value], value .. " is a documented code")
	end
end)

test("shooting spends ammunition and damages on the server", function()
	local w, who, officer, walker = duel()
	local result = w.act(who, "Fire", walker, { damage = 1000, hits = { { bodyId = walker.id } } })
	expect(result.ok, "fired")
	equal(officer.state.ammo.Pistol, 11, "one round")
	equal(walker.state.health, 75, "configured damage, not the client's")
	equal(walker.handle.health, 75, "rig mirrors the registry")
	local event = w.combatEvents[#w.combatEvents]
	expect(event.type == "Fired" and event.hits[1].damage == 25 and not event.hits[1].killed, "confirmation")
	equal(event.state.ammo.Pistol, 11, "state in the reply")
	for _ = 1, 3 do
		w.wait(weapons.Pistol.fireInterval)
		w.act(who, "Fire", walker)
	end
	equal(walker.state.health, 0, "dead after four")
	expect(w.combatEvents[#w.combatEvents].hits[1].killed, "kill confirmed")
	expect(
		walker.controller.kind == "Unavailable" and not w.handoff:isCurrent(walker.handle.lease),
		"no AI on a corpse"
	)
	w.wait(1)
	w.act(who, "Fire", walker)
	equal(#w.combatEvents[#w.combatEvents].hits, 0, "corpses take no more damage")
end)

test("firing cadence", function()
	local w, who, officer, walker = duel()
	w.act(who, "Fire", walker)
	equal(code(w.act(who, "Fire", walker)), "TooFast", "immediate second shot")
	equal(officer.state.ammo.Pistol, 11, "no ammunition spent")
	w.wait(weapons.Pistol.fireInterval - Config.combat.cadenceTolerance + 0.001)
	expect(w.act(who, "Fire", walker).ok, "slightly early is tolerated")
	-- Spamming cannot exceed the configured rate on average.
	local soldier = w.soldier(1)
	local other = w.service:addConsciousness(2)
	assert(w.service:embody(other.id, soldier.id), "embody")
	local fired = 0
	for _ = 1, 100 do
		w.wait(0.03)
		if w.act(other, "Fire", officer).ok then
			fired += 1
		end
	end
	expect(fired <= math.ceil(3 / weapons.AssaultRifle.fireInterval) + 1, `rate held ({fired} shots in 3 s)`)
end)

test("magazine, reserve and reload", function()
	local w = World.new()
	local officer = w.officer(0, { ammo = { Pistol = 1 }, reserve = { Pistol = 15 } })
	local who = w.player(officer)
	local walker = w.walker(10, 100)
	equal(code(w.act(who, "Reload", nil, { weapon = "Shotgun" })), "WrongWeapon", "not equipped")
	w.act(who, "Fire", walker)
	w.wait(1)
	equal(code(w.act(who, "Fire", walker)), "Empty", "empty")
	expect(w.act(who, "Reload").ok, "reload starts")
	equal(officer.state.ammo.Pistol, 0, "nothing loaded yet")
	equal(code(w.act(who, "Fire", walker)), "Reloading", "no fire while reloading")
	equal(code(w.act(who, "Reload")), "Reloading", "no second reload")
	w.wait(weapons.Pistol.reloadTime - 0.1)
	w.combat:update()
	equal(officer.state.ammo.Pistol, 0, "not early")
	w.wait(0.1)
	w.combat:update()
	equal(officer.state.ammo.Pistol, 12, "full magazine")
	equal(officer.state.reserve.Pistol, 3, "reserve reduced")
	equal(code(w.act(who, "Reload")), "MagazineFull", "full")
	officer.state.ammo.Pistol = 2
	w.act(who, "Reload")
	w.wait(weapons.Pistol.reloadTime)
	w.act(who, "Fire", walker) -- a due reload completes even before the next update
	equal(officer.state.ammo.Pistol, 4, "partial reload from the remaining reserve")
	equal(officer.state.reserve.Pistol, 0, "reserve empty")
	equal(code(w.act(who, "Reload")), "NoReserve", "nothing left")
end)

test("reload is interrupted by switching, control change and death", function()
	local w = World.new()
	local soldier = w.soldier(0, { ammo = { AssaultRifle = 5, Shotgun = 2 } })
	local spare = w.officer(1)
	local who = w.player(soldier)
	local function settle()
		w.wait(10)
		w.combat:update()
	end

	w.act(who, "Reload")
	w.act(who, "Equip", nil, { weapon = "Shotgun" })
	settle()
	equal(soldier.state.ammo.AssaultRifle, 5, "switching cancels")

	w.act(who, "Equip", nil, { weapon = "AssaultRifle" })
	w.wait(1)
	w.act(who, "Reload")
	expect(w.service:request(who.id, w.ask(who, spare)).ok, "leave mid-reload")
	settle()
	equal(soldier.state.ammo.AssaultRifle, 5, "leaving cancels")
	expect(w.service:request(who.id, w.ask(who, soldier)).ok, "return")
	equal(soldier.state.ammo.AssaultRifle, 5, "possession does not refill")
	equal(soldier.state.reserve.AssaultRifle, weapons.AssaultRifle.reserve, "reserve kept")
	equal(soldier.state.ammo.Shotgun, 2, "second weapon kept")

	w.act(who, "Reload")
	w.wait(0.1)
	w.service:request(who.id, w.ask(who, spare)) -- on cooldown, rejected
	expect(soldier.state.reload, "a rejected transfer does not interrupt")
	settle()
	equal(soldier.state.ammo.AssaultRifle, 30, "completes")

	soldier.state.ammo.AssaultRifle = 3
	w.act(who, "Reload")
	w.vitals:damage(soldier.id, 500)
	settle()
	equal(soldier.state.ammo.AssaultRifle, 3, "death cancels")
end)

test("weapon switching", function()
	local w = World.new()
	local soldier = w.soldier(0)
	local who = w.player(soldier)
	local walker = w.walker(10)
	equal(code(w.act(who, "Equip", nil, { weapon = "Pistol" })), "NoWeapon", "not carried")
	equal(code(w.act(who, "Equip", nil, { weapon = "AssaultRifle" })), "AlreadyEquipped", "already")
	expect(w.act(who, "Equip", nil, { weapon = "Shotgun" }).ok, "switched")
	equal(w.shown[soldier.handle], "Shotgun", "shown on the rig")
	equal(code(w.act(who, "Fire", walker)), "TooFast", "switching takes time")
	equal(code(w.act(who, "Fire", walker, { weapon = "AssaultRifle" })), "WrongWeapon", "holstered weapon")
	w.wait(Config.combat.switchTime)
	expect(w.act(who, "Fire", walker).ok, "shotgun fires")
	equal(soldier.state.ammo.Shotgun, 5, "one shell")
end)

test("shotgun pellets apply once per target", function()
	local w = World.new()
	local who = w.player(w.soldier(0, { equipment = { "Shotgun" } }))
	local walker = w.walker(5)
	w.act(who, "Fire", walker)
	equal(w.pellets, weapons.Shotgun.pellets, "eight rays")
	equal(#w.reports, 1, "one damage application")
	near(walker.state.health, 100 - 8 * 12, "summed")
	-- Spread stays inside the cone and never produces a bad direction.
	local directions = {}
	w.onRaycast = function(_, _, direction)
		table.insert(directions, direction)
		return nil
	end
	local rolls = { 1, 0.25, 0.7, 0.5 }
	local index = 0
	w.random = function()
		index += 1
		return rolls[index % #rolls + 1]
	end
	w.wait(1)
	w.act(who, "Fire", walker)
	for _, direction in directions do
		local length = math.sqrt(direction.x ^ 2 + direction.y ^ 2 + direction.z ^ 2)
		near(length, 1, "unit direction")
		local angle = math.deg(math.acos(math.clamp(direction.x, -1, 1)))
		expect(angle <= weapons.Shotgun.spreadDegrees + 0.01, `inside the cone ({angle})`)
	end
end)

test("invalid, stale and duplicate requests change nothing", function()
	local w, who, officer, walker = duel()
	local spare = w.officer(1)
	local function refused(expected: string, overrides: any, action: string?)
		w.wait(1)
		local result = w.act(who, action or "Fire", walker, overrides)
		equal(result.code, expected, expected)
	end
	refused("InvalidRequest", { aim = "north" })
	refused("InvalidRequest", { aim = { x = 0 / 0, y = 0, z = 0 } })
	refused("InvalidRequest", { aim = { x = math.huge, y = 0, z = 0 } })
	refused("InvalidRequest", { action = "Give" })
	refused("InvalidRequest", { generation = 0.5 })
	refused("InvalidRequest", { requestId = -1 })
	refused("InvalidAim", { aim = { x = 0, y = 1.5, z = 0 } })
	refused("InvalidAim", { aim = { x = 1e6, y = 0, z = 0 } })
	refused("SessionMismatch", { sessionId = "Other" })
	refused("SourceMismatch", { bodyId = spare.id })
	refused("StaleController", { generation = officer.generation + 1 })
	refused("WrongWeapon", { weapon = "AssaultRifle" })
	equal(w.combat:request(who.id, nil).code, "InvalidRequest", "no payload")
	equal(w.combat:request("S:C99", {}).code, "SessionClosed", "unknown sender")
	equal(officer.state.ammo.Pistol, 12, "no ammunition spent")
	equal(walker.state.health, 100, "no damage")

	w.wait(1)
	local result, payload = w.act(who, "Fire", walker)
	expect(result.ok, "valid shot")
	w.wait(1)
	equal(w.combat:request(who.id, payload).code, "StaleRequest", "replay")
	equal(w.combatEvents[#w.combatEvents].lastRequestId, payload.requestId, "sequence reported")
	equal(officer.state.ammo.Pistol, 11, "replay spends nothing")

	w.wait(10)
	local events = #w.combatEvents
	local limited = 0
	for _ = 1, 40 do
		if w.act(who, "Fire", walker).code == "RateLimited" then
			limited += 1
		end
	end
	expect(limited >= 40 - Config.combat.requestBurst, "rate limited")
	expect(#w.combatEvents - events <= Config.combat.requestBurst, "no reply to the excess")

	local idle = w.service:addConsciousness(3)
	equal(code(w.act(idle, "Fire", walker)), "NotEmbodied", "no body")
end)

test("no combat during an unresolved or failed transfer", function()
	local w, who, officer, walker = duel()
	local spare = w.officer(1)
	local started = w.service:begin(who.id, w.ask(who, spare))
	expect(started.ok, "pending")
	equal(code(w.act(who, "Fire", walker)), "Transferring", "pending transfer blocks")
	w.service:commit(started.transferId)
	expect(w.act(who, "Fire", walker, { weapon = "Pistol" }).ok, "new body can fire")
	equal(officer.state.ammo.Pistol, 12, "old body untouched")

	w.wait(10)
	w.onAttach = function()
		error("engine is broken")
	end
	w.service:request(who.id, w.ask(who, officer))
	equal(who.phase, "Faulted", "faulted")
	equal(code(w.act(who, "Fire", walker)), "NotEmbodied", "faulted cannot shoot")
end)

test("engine hit results are validated", function()
	local w, who, officer, walker = duel()
	local bad = {
		{ position = { x = 10, y = 0, z = 0 }, distance = weapons.Pistol.range + 5, bodyId = walker.id },
		{ position = { x = 0 / 0, y = 0, z = 0 }, distance = 10, bodyId = walker.id },
		{ position = { x = 10, y = 0, z = 0 }, distance = 0 / 0, bodyId = walker.id },
		{ position = { x = 0, y = 0, z = 0 }, distance = 0, bodyId = officer.id },
		{ position = { x = 10, y = 0, z = 0 }, distance = 10, bodyId = "S:B99" },
	}
	for _, hit in bad do
		w.wait(1)
		w.onRaycast = function()
			return hit
		end
		expect(w.act(who, "Fire", walker).ok, "shot is spent")
	end
	equal(walker.state.health, 100, "no damage")
	equal(officer.state.health, 100, "no self damage")
end)

test("damage multipliers follow control at the moment of damage", function()
	local w = World.new()
	local first = w.officer(0)
	local second = w.officer(2)
	local who = w.player(first)
	local walker = w.walker(4, 100)
	local function lease(body: any): any
		return w.handoff:grant(body.id)
	end
	local function shoot(aimAt: any)
		w.wait(2)
		expect(w.act(who, "Fire", aimAt).ok, "player shot")
	end
	local function aiShoot(body: any)
		w.wait(2)
		expect(w.combat:fireAsAI(lease(body), { x = walker.handle.x, y = 1.5, z = 0 }).ok, "AI shot")
	end
	local function bite(body: any)
		w.wait(2)
		expect(w.combat:meleeAsAI(lease(walker), body.id).ok, "bite")
	end
	local function last(): any
		return w.reports[#w.reports]
	end

	-- The hosts stand on opposite sides of the walker, so neither blocks the other.
	second.handle.x = 6
	shoot(walker)
	near(last().applied, 25, "player human to infected: 100%")
	aiShoot(second)
	near(last().applied, 25 * 0.15, "AI human to infected: 15%")
	bite(first)
	near(last().applied, 10, "infected to player human: 100%")
	bite(second)
	near(last().applied, 10 * 0.2, "infected to AI human: 20%")

	local before = { first.state.health, second.state.health }
	expect(w.service:request(who.id, w.ask(who, second)).ok, "switch")
	expect(first.state.health == before[1] and second.state.health == before[2], "transfer changes no health")
	bite(second)
	near(last().applied, 10, "new body takes full damage at once")
	bite(first)
	near(last().applied, 2, "old body is reduced at once")
	aiShoot(first)
	near(last().applied, 25 * 0.15, "old body deals reduced damage")

	-- No damage within a faction.
	w.wait(20)
	local health = first.state.health
	walker.handle.x = 100
	w.act(who, "Fire", first)
	equal(first.state.health, health, "no friendly fire")
end)

test("AI interfaces respect leases, range and cadence", function()
	local w = World.new()
	local soldier = w.soldier(0)
	local walker = w.walker(4)
	local other = w.walker(5)
	local stale = w.handoff:grant(soldier.id)
	local bite = w.handoff:grant(walker.id)
	equal(w.combat:meleeAsAI(bite, other.id).code, "InvalidTarget", "no infected on infected")
	expect(w.combat:meleeAsAI(bite, soldier.id).ok, "bite")
	equal(w.combat:meleeAsAI(bite, soldier.id).code, "TooFast", "attack interval")
	w.wait(2)
	soldier.handle.occluded = true
	equal(w.combat:meleeAsAI(bite, soldier.id).code, "Obstructed", "wall")
	soldier.handle.occluded = false
	soldier.handle.x = 50
	equal(w.combat:meleeAsAI(bite, soldier.id).code, "OutOfRange", "range")
	soldier.handle.x = 0
	equal(w.combat:meleeAsAI(stale, walker.id).code, "NoWeapon", "humans have no melee")

	local who = w.service:addConsciousness(1)
	assert(w.service:embody(who.id, soldier.id), "embody")
	local ammo = soldier.state.ammo.AssaultRifle
	local aim = { x = 4, y = 1.5, z = 0 }
	equal(w.combat:fireAsAI(stale, aim).code, "StaleController", "delayed AI shot")
	equal(w.combat:reloadAsAI(stale).code, "StaleController", "delayed AI reload")
	w.service:removeConsciousness(who.id)
	equal(w.combat:fireAsAI(stale, aim).code, "StaleController", "old lease stays dead")
	equal(soldier.state.ammo.AssaultRifle, ammo, "nothing spent")
	expect(w.combat:fireAsAI(w.handoff:grant(soldier.id), aim).ok, "a new lease works")
end)

test("health, ammunition and infection survive repeated possession", function()
	local w = World.new()
	local a = w.officer(0, { health = 77, infection = 9, ammo = { Pistol = 7 } })
	local b = w.soldier(1, { health = 120, infection = 30, ammo = { AssaultRifle = 11 } })
	local who = w.player(a)
	for _ = 1, 4 do
		w.wait(10)
		expect(w.service:request(who.id, w.ask(who, b)).ok, "to b")
		w.wait(10)
		expect(w.service:request(who.id, w.ask(who, a)).ok, "to a")
	end
	expect(a.state.health == 77 and a.state.infection == 9 and a.state.ammo.Pistol == 7, "a unchanged")
	expect(
		b.state.health == 120 and b.state.infection == 30 and b.state.ammo.AssaultRifle == 11,
		"b unchanged"
	)
end)

test("one health pathway", function()
	local w, who, officer = duel()
	w.vitals:observe(officer.id, 100.004)
	equal(officer.state.health, 100, "rounding is not a change")
	w.vitals:observe(officer.id, 60)
	equal(officer.state.health, 60, "world damage is recorded")
	w.vitals:observe(officer.id, 90)
	equal(officer.state.health, 60, "the rig cannot heal")
	equal(officer.handle.health, 60, "and is corrected")
	for _, amount in { -5, 0, 0 / 0, math.huge } do
		equal((w.vitals:damage(officer.id, amount)), 0, "bad amount ignored")
	end
	w.vitals:observe(officer.id, 0)
	equal(officer.state.health, 0, "death")
	expect(
		w.events[#w.events].type == "EmergencyStarted" and w.registry:bodyOf(who.id) == nil,
		"control ends"
	)
	equal(code(w.act(who, "Fire", officer)), "NotEmbodied", "the dead cannot shoot")
end)

test("state updates are complete and bounded", function()
	local w, who, officer, walker = duel()
	walker.handle.x = 4 -- within melee range
	w.combat:update()
	local events = #w.combatEvents
	w.combat:update()
	equal(#w.combatEvents, events, "nothing changed, nothing sent")
	for _ = 1, 5 do
		w.wait(2)
		expect(w.combat:meleeAsAI(w.handoff:grant(walker.id), officer.id).ok, "bite")
	end
	w.combat:update()
	equal(#w.combatEvents, events + 1, "five hits, one update")
	equal(w.combatEvents[#w.combatEvents].state.health, 50, "newest health")
	w.act(who, "Fire", walker)
	events = #w.combatEvents
	w.combat:update()
	equal(#w.combatEvents, events, "the reply already carried the state")
	w.act(who, "Reload")
	w.wait(weapons.Pistol.reloadTime)
	w.combat:update()
	equal(w.combatEvents[#w.combatEvents].state.ammo.Pistol, 12, "reload completion published")
	w.service:query(who.id, { kind = "Sync", queryId = 1 })
	local body = w.events[#w.events].body
	expect(body.health == 50 and body.ammo.Pistol == 12 and body.generation == officer.generation, "snapshot")
end)

-- Both clients wired to both services. Messages wait until delivered.
local function linked(): any
	local w = World.new()
	local officer = w.officer(0)
	local soldier = w.soldier(40, { ammo = { AssaultRifle = 17 } }) -- beyond the target
	local walker = w.walker(30, 100)
	local who = w.service:addConsciousness(1)
	local link: any =
		{ w = w, officer = officer, soldier = soldier, walker = walker, up = {}, down = {}, notes = {} }
	link.possession = PossessionClient.new({
		settings = Config.control,
		now = function()
			return w.time
		end,
		sendRequest = function(payload)
			table.insert(link.up, { "possess", table.clone(payload) })
		end,
		sendRestart = function() end,
		sendQuery = function(payload)
			table.insert(link.up, { "query", table.clone(payload) })
		end,
		notify = function() end,
	})
	link.combat = CombatClient.new({
		settings = Config.combat,
		weapons = weapons :: any,
		now = function()
			return w.time
		end,
		send = function(payload)
			table.insert(link.up, { "combat", table.clone(payload) })
		end,
		notify = function(note)
			table.insert(link.notes, note)
		end,
	})
	w.deliver = function(event)
		table.insert(link.down, { "possess", table.clone(event) })
	end
	w.deliverCombat = function(event)
		table.insert(link.down, { "combat", table.clone(event) })
	end
	local function sync()
		local state = link.possession.state
		link.combat:sync(state.sessionId, state.body)
		link.combat:setSuppressed(state.phase ~= "Active" or state.pending ~= nil or state.targeting.open)
	end
	function link.flush()
		while #link.up > 0 or #link.down > 0 do
			local message = table.remove(link.up, 1)
			if message then
				if message[1] == "possess" then
					w.service:request(who.id, message[2])
				elseif message[1] == "query" then
					w.service:query(who.id, message[2])
				else
					w.combat:request(who.id, message[2])
				end
			end
			local reply = table.remove(link.down, 1)
			if reply then
				if reply[1] == "possess" then
					link.possession:handle(reply[2])
				else
					link.combat:handle(reply[2])
				end
				sync()
			end
		end
		sync()
	end
	function link.tick(seconds: number, aimAt: any?)
		w.wait(seconds)
		w.combat:update()
		sync()
		link.combat:update(function()
			local target = aimAt or walker
			return { x = target.handle.x, y = 1.5, z = 0 }
		end)
	end
	function link.click(aimAt: any?)
		link.combat:triggerDown()
		link.tick(0.3, aimAt)
		link.combat:triggerUp()
		link.flush()
	end
	function link.transfer(target: any)
		link.possession:requestTarget(target.id)
		sync()
		link.flush()
	end
	function link.hud(): any
		return HudModel.build(link.possession.state, 0, link.combat:display(), false)
	end
	link.possession:start()
	w.service:embody(who.id, officer.id)
	link.flush()
	return link
end

test("HUD follows combat and possession", function()
	local link = linked()
	equal(link.hud().weapon.ammo, "12 / 48", "initial")
	link.combat:triggerDown()
	link.tick(0.3)
	equal(link.hud().weapon.ammo, "11 / 48", "predicted before the reply")
	link.flush()
	equal(link.hud().weapon.ammo, "11 / 48", "confirmed")
	equal(link.hud().marker, "hit", "hit confirmation")
	link.tick(1)
	equal(#link.up, 0, "semi-automatic fires once per press")

	link.w.wait(2)
	link.w.combat:meleeAsAI(link.w.handoff:grant(link.walker.id), link.officer.id)
	link.walker.handle.x = 3
	link.w.wait(2)
	link.w.combat:meleeAsAI(link.w.handoff:grant(link.walker.id), link.officer.id)
	link.w.combat:update()
	link.flush()
	equal(link.hud().host.health, "HP 90 / 100", "damage shown without a possession event")
	expect(link.hud().hurt, "damage cue")

	link.walker.handle.x = 30
	link.transfer(link.soldier)
	equal(link.hud().host.title, "Soldier", "new host")
	equal(link.hud().weapon.ammo, "17 / 90", "its ammunition")
	link.combat:triggerDown()
	for _ = 1, 3 do
		link.tick(weapons.AssaultRifle.fireInterval)
		link.flush()
	end
	link.combat:triggerUp()
	equal(link.hud().weapon.ammo, "14 / 90", "automatic while held")
	link.combat:switchWeapon()
	link.flush()
	equal(link.hud().weapon.name, "Shotgun", "switched")

	link.w.wait(10)
	link.transfer(link.officer)
	equal(link.hud().weapon.ammo, "11 / 48", "back to the officer's magazine")
	equal(link.hud().host.health, "HP 90 / 100", "and health")
	link.w.wait(10)
	link.transfer(link.soldier)
	equal(link.hud().weapon.name, "Shotgun", "the soldier kept the shotgun out")
end)

test("client input rules", function()
	local link = linked()
	link.officer.state.ammo.Pistol = 1
	link.officer.state.reserve.Pistol = 5
	link.officer.state.version += 1
	link.w.combat:update()
	link.flush()
	link.click()
	equal(link.hud().weapon.status, "RELOAD", "empty")
	link.click()
	equal(link.hud().weapon.status:sub(1, 9), "RELOADING", "firing empty starts a reload")
	link.click()
	equal(link.w.registry:get(link.officer.id).state.ammo.Pistol, 0, "no shot while reloading")
	link.tick(weapons.Pistol.reloadTime)
	link.flush()
	equal(link.hud().weapon.ammo, "5 / 0", "reloaded from reserve")

	-- Possession and combat input cannot act at the same time.
	link.possession:press()
	link.tick(0.3)
	link.up = {}
	link.combat:triggerDown()
	link.tick(0.3)
	equal(#link.up, 0, "no shot while targeting")
	link.possession:cancel()
	link.tick(0)
	link.combat:triggerDown()
	link.possession:press()
	link.tick(0)
	expect(not link.combat.state.trigger, "opening targeting releases the trigger")
	link.possession:cancel()
	link.tick(0)

	link.possession:requestTarget(link.soldier.id)
	link.tick(0)
	link.up = { link.up[1] }
	link.combat:triggerDown()
	link.combat:reload()
	link.combat:switchWeapon()
	link.tick(0.3)
	equal(#link.up, 1, "only the transfer is in flight")
	link.combat:triggerDown()
	link.flush()
	link.tick(0.3)
	equal(#link.up, 0, "a held trigger does not carry into the new body")
end)

test("client reconciles lost and rejected requests", function()
	local link = linked()
	link.combat:triggerDown()
	link.tick(0.3)
	link.up = {} -- the request is lost
	equal(link.combat:magazine(), 11, "predicted")
	link.tick(Config.combat.unansweredTimeout + 0.1)
	equal(link.combat:magazine(), 12, "restored")

	link.w.combat:request(link.possession.state.sessionId .. ":C1", {
		requestId = 50,
		sessionId = link.possession.state.sessionId,
		bodyId = "x",
		generation = 1,
		action = "Reload",
		weapon = "Pistol",
	})
	link.down = {}
	link.click()
	link.click()
	equal(link.w.registry:get(link.officer.id).state.ammo.Pistol, 11, "sequence recovered after StaleRequest")

	link.w.registry:releasePlayer(link.officer.id)
	link.w.registry:assignPlayer(link.officer.id, link.possession.state.sessionId .. ":C1")
	link.click()
	expect(link.notes[#link.notes].kind ~= "result", "stale control period is refused")
	local asked = false
	for _, note in link.notes do
		asked = asked or note.kind == "resync"
	end
	expect(asked, "client asks to resynchronize")
end)

test("recoil returns and asset retries are bounded", function()
	local recoil = Recoil.new()
	recoil:kick(3)
	recoil:kick(3)
	local total, peak = 0, 0
	for _ = 1, 600 do
		total += recoil:step(1 / 60)
		peak = math.max(peak, total)
	end
	expect(peak > 1 and peak <= 8, "kicks")
	near(total, 0, "returns exactly")

	local reports = {}
	local budget = AssetBudget.new(3, 1, function(key)
		table.insert(reports, key)
	end)
	local attempts = 0
	for tick = 0, 1000 do
		if budget:canTry("walk", tick / 10) then
			attempts += 1
			budget:failed("walk", tick / 10, "nope")
		end
	end
	equal(attempts, 3, "three attempts")
	equal(#reports, 1, "reported once")
	budget:disable("walk", "again")
	equal(#reports, 1, "still once")
	expect(budget:canTry("run", 0), "other assets unaffected")
end)

test("infected are never possession targets", function()
	local w, who, _, walker = duel()
	w.service:query(who.id, { kind = "Targets", queryId = 1 })
	equal(#w.events[#w.events].targets, 0, "not offered")
	equal(w.service:request(who.id, w.ask(who, walker)).code, "ClassNotPermitted", "refused")
end)

print(`combat.spec: {tests} simulated tests, {World.checks} checks passed`)
