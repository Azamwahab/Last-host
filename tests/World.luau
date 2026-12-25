-- Test double for the engine around the real PossessionService. Nothing here says
-- anything about real Player.Character, physics or network ownership behavior.
local AIHandoff = require("../src/server/Core/AIHandoff")
local Config = require("../src/shared/Config")
local HostRegistry = require("../src/server/Core/HostRegistry")
local PossessionService = require("../src/server/Core/PossessionService")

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
		isClassPermitted = function(classId)
			return classId ~= "Forbidden"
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
			elseif not (body.controller.kind == "Unavailable" and body.controller.reason == "Disabled" and world.owner[body.handle]) then
				equal(world.owner[body.handle], nil, `{label}: free body has no client owner`)
			end
		end
	end
	return world
end

return World
