-- Test double for the engine around the real PossessionService. Nothing here says
-- anything about real Player.Character, physics or network ownership behavior.
local AIHandoff = require("../src/server/Core/AIHandoff")
local CombatService = require("../src/server/Core/CombatService")
local Config = require("../src/shared/Config")
local HostRegistry = require("../src/server/Core/HostRegistry")
local PossessionService = require("../src/server/Core/PossessionService")
local RunStats = require("../src/server/Core/RunStats")
local Vitals = require("../src/server/Core/Vitals")

local World = {}

World.checks = 0

local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	World.checks += 1
end
local function equal(actual: any, expected: any, label: string)
	expect(actual == expected, `{label} (expected {expected}, got {actual})`)
end

World.expect = expect
World.equal = equal

function World.new(sessionId: string?)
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
		onDetach = nil,
		onRelease = nil,
		deliver = nil, -- set to receive events as a client would
	}
	local registry = HostRegistry.new(sessionId or "S")
	world.registry = registry
	world.handoff = AIHandoff.new(registry, {
		start = function(body, lease)
			world.aiStarts[body.id] = (world.aiStarts[body.id] or 0) + 1
			body.handle.lease = lease
			if world.director then
				world.director:start(body, lease)
			end
		end,
		stop = function(body)
			world.aiStops[body.id] = (world.aiStops[body.id] or 0) + 1
			if world.director then
				world.director:stop(body)
			end
		end,
	}, function(message)
		table.insert(world.logs, message)
	end)
	world.stats = RunStats.new({
		registry = registry,
		factionOf = function(classId)
			local class = Config.hostClasses[classId]
			return class and class.faction
		end,
		contributionShare = Config.run.contributionShare,
		survivors = function()
			local living = 0
			for _, body in registry:all() do
				living += if body.classId ~= "Walker" and body.state.health > 0 then 1 else 0
			end
			return living
		end,
		now = function()
			return world.time
		end,
	})
	world.service = PossessionService.new({
		stats = world.stats,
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
			anchor = function(body)
				if world.onAnchor then
					world.onAnchor(body)
				end
				local x = body.handle.x
				return if x then { root = { x = x, y = 0, z = 0 }, eye = { x = x, y = 1.5, z = 0 } } else nil
			end,
			distanceFrom = function(anchor, target)
				return if target.handle.x then math.abs(anchor.root.x - target.handle.x) else nil
			end,
			hasLineOfSightFrom = function(_, target)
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
				if world.onDetach then
					world.onDetach(body)
				end
				world.owner[body.handle] = nil
			end,
			release = function(id)
				if world.onRelease then
					world.onRelease(id)
				end
				world.character[id] = nil
			end,
		},
		settings = Config.possession,
		isPlausible = function(body)
			return not body.handle.doubted
		end,
		isClassPermitted = function(classId)
			local class = Config.hostClasses[classId]
			return classId ~= "Forbidden" and (not class or class.possessable)
		end,
		now = function()
			return world.time
		end,
		emit = function(id, event)
			event.to = id
			table.insert(world.events, event)
			if world.deliver then
				world.deliver(event)
			end
		end,
		log = function(message)
			table.insert(world.logs, message)
		end,
	})

	-- Combat: bodies stand on a line, so a ray along x hits the next living one.
	world.combatEvents = {}
	world.reports = {}
	world.shown = {} -- rig -> equipped weapon last displayed
	world.pellets = 0
	world.random = function()
		return 0 -- no spread
	end
	world.onRaycast = nil
	world.deliverCombat = nil
	world.vitals = Vitals.new({
		registry = registry,
		show = function(body, health)
			body.handle.health = health
		end,
		died = function(bodyId)
			world.service:bodyLost(bodyId, "Dead")
		end,
	})
	world.combat = CombatService.new({
		registry = registry,
		handoff = world.handoff,
		vitals = world.vitals,
		engine = {
			shotOrigin = function(body)
				return if body.handle.x then { x = body.handle.x, y = 1.5, z = 0 } else nil
			end,
			raycast = function(shooter, origin, direction, range)
				world.pellets += 1
				if world.onRaycast then
					return world.onRaycast(shooter, origin, direction, range)
				end
				local best, bestDistance = nil, range
				for _, body in registry:all() do
					local ahead = (body.handle.x - origin.x) * direction.x
					if body ~= shooter and body.state.health > 0 and ahead > 0 and ahead <= bestDistance then
						best, bestDistance = body, ahead
					end
				end
				if not best or math.abs(direction.x) < 0.9 then
					return nil
				end
				return {
					position = { x = best.handle.x, y = 1.5, z = 0 },
					distance = bestDistance,
					bodyId = if best.handle.occluded then nil else best.id,
				}
			end,
			distance = function(a, b)
				return math.abs(a.handle.x - b.handle.x)
			end,
			hasLineOfSight = function(_, target)
				return not target.handle.occluded
			end,
			hasReach = function(_, target)
				return not target.handle.behindLowWall
			end,
			showWeapon = function(body)
				world.shown[body.handle] = body.state.equipped
			end,
		},
		settings = Config.combat,
		weapons = Config.weapons,
		classOf = function(classId)
			return (Config.hostClasses[classId] or Config.hostClasses.Civilian) :: any
		end,
		control = function(id)
			return world.service:control(id)
		end,
		now = function()
			return world.time
		end,
		random = function()
			return world.random()
		end,
		emit = function(id, event)
			event.to = id
			table.insert(world.combatEvents, event)
			if world.deliverCombat then
				world.deliverCombat(event)
			end
		end,
		onShot = function(body)
			if world.director then
				world.director:shot(body)
			end
		end,
		onDamage = function(report)
			table.insert(world.reports, report)
			world.stats:damaged(report)
			if world.director then
				world.director:damaged(report.attackerId, report.targetId, report.applied)
			end
		end,
		log = function(message)
			table.insert(world.logs, message)
		end,
	})

	function world.body(x: number, options: any?): any
		local o = options or {}
		local equipment = o.equipment or {}
		local ammo, reserve = {}, {}
		for _, id in equipment do
			local weapon = Config.weapons[id]
			ammo[id] = if o.ammo and o.ammo[id] then o.ammo[id] elseif weapon then weapon.magazine else 0
			reserve[id] = if o.reserve and o.reserve[id]
				then o.reserve[id]
				elseif weapon then weapon.reserve
				else 0
		end
		return assert(world.service:addBody({
			classId = o.classId or "Civilian",
			handle = { x = x, ready = true, occluded = o.occluded },
			state = {
				health = o.health or 80,
				maxHealth = o.maxHealth or 80,
				infection = o.infection or 0,
				ammo = o.ammo and not o.equipment and o.ammo or ammo,
				reserve = reserve,
				equipment = equipment,
			},
			unavailableReason = o.unavailable,
		}))
	end
	function world.soldier(x: number, options: any?): any
		local o = options or {}
		o.classId = "Soldier"
		o.equipment = o.equipment or { "AssaultRifle", "Shotgun" }
		o.health, o.maxHealth = o.health or 150, 150
		return world.body(x, o)
	end
	function world.officer(x: number, options: any?): any
		local o = options or {}
		o.classId = "PoliceOfficer"
		o.equipment = o.equipment or { "Pistol" }
		o.health, o.maxHealth = o.health or 100, 100
		return world.body(x, o)
	end
	function world.walker(x: number, health: number?): any
		return world.body(x, { classId = "Walker", health = health or 100, maxHealth = 100 })
	end
	-- A combat request as a well-behaved client would send it.
	function world.act(who: any, action: string, aimAt: any?, overrides: any?): (any, any)
		world.combatId = world.combatId or {}
		world.combatId[who.id] = (world.combatId[who.id] or 0) + 1
		local body = registry:bodyOf(who.id)
		local payload: any = {
			requestId = world.combatId[who.id],
			sessionId = registry.sessionId,
			bodyId = if body then body.id else "none",
			generation = if body then body.generation else 1,
			action = action,
			weapon = if body then body.state.equipped or "Pistol" else "Pistol",
			aim = if aimAt then { x = aimAt.handle.x, y = 1.5, z = 0 } else nil,
		}
		for key, value in overrides or {} do
			payload[key] = value
		end
		return world.combat:request(who.id, payload), payload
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
	-- A rescue request as a well-behaved client would send it.
	function world.askRescue(who: any, target: any, overrides: any?): any
		local emergency = who.emergency
		local request = world.ask(who, target, {
			sourceBodyId = if emergency then emergency.bodyId else "none",
			emergencyId = if emergency then emergency.id else "S:E0",
		})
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
			elseif
				not (
					body.controller.kind == "Unavailable"
					and body.controller.reason == "Disabled"
					and world.owner[body.handle]
				)
			then
				equal(world.owner[body.handle], nil, `{label}: free body has no client owner`)
			end
		end
	end
	return world
end

return World
