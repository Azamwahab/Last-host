--!strict
--[[
	Studio-only test bench with two modes. Fixtures (the start): one host per possession
	case and stationary infected targets, with AI frozen. Encounter: the live fight the
	main build runs. Shooting uses the ordinary request path. The one extra remote is
	created here at run time, so it cannot exist in the main build. On the urban map there
	are no fixtures, so it starts with the encounter.

	Stress presets replace everyone but the player with a chosen number of infected. They
	are the only place where the population limits are raised.

	A restart replaces the session, so commands always look up the current one. The mode
	survives a restart. Survival cases kill the player's host the way damage would.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Config = require(shared:WaitForChild("Config"))

local DevTest = {}

local REMOTE_NAME = "LastHostDevTest"
local BARRICADE_NAME = "DevTestBarricade"

type Case = {
	marker: string,
	classId: string,
	options: { [string]: any },
	controlled: boolean?,
}

-- Slot number = position in this list. Unusual values make state resets easy to spot.
local CASES: { Case } = {
	{
		marker = "Human_Open_A",
		classId = "Soldier",
		options = {
			health = 97,
			infection = 12,
			equipment = { "AssaultRifle", "Shotgun" },
			ammo = { AssaultRifle = 17, Shotgun = 4 },
		},
	},
	{ marker = "Human_Open_B", classId = "Civilian", options = { health = 61 } },
	{ marker = "Human_Occluded", classId = "Civilian", options = { health = 62 } },
	{
		marker = "Human_Unavailable",
		classId = "Civilian",
		options = { health = 63, unavailableReason = "Disabled" },
	},
	{ marker = "Human_Controlled", classId = "PoliceOfficer", options = { health = 64 }, controlled = true },
}
local TARGETS = { "Zombie_Near", "Zombie_North", "Zombie_East" }

local function short(bodyId: string): string
	return bodyId:match("[^:]+$") or bodyId
end

local function dump(session: any)
	for _, body in session.registry:all() do
		local state = body.state
		local ammo = {}
		for name, count in state.ammo do
			table.insert(ammo, `{name}={count}/{state.reserve[name] or 0}`)
		end
		print(
			`  {short(body.id)} {body.classId} {body.controller.kind} gen={body.generation}`
				.. ` hp={state.health}/{state.maxHealth} infection={state.infection} ammo=[{table.concat(
					ammo,
					","
				)}]`
		)
	end
end

local function position(body: any): Vector3?
	local root = (body.handle :: Model):FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- The living body closest to `from` that passes the filter.
local function nearest(session: any, from: any, accept: (any) -> boolean): any
	local origin = position(from)
	local best, bestDistance = nil, math.huge
	for _, body in session.registry:all() do
		local at = position(body)
		if origin and at and body ~= from and body.state.health > 0 and accept(body) then
			local distance = (at - origin).Magnitude
			if distance < bestDistance then
				best, bestDistance = body, distance
			end
		end
	end
	return best
end

local function isInfected(body: any): boolean
	return body.classId == "Walker"
end

local function report(name: string, result: any)
	print(`[DevTest] {name}: {if result.ok then "done" else result.code}`)
end

local function spawnTargets(session: any, markers: Instance)
	for _, body in session.registry:all() do
		if isInfected(body) then
			(body.handle :: Model):Destroy()
		end
	end
	for _, name in TARGETS do
		local marker = markers:FindFirstChild(name) :: BasePart
		if not session:spawnHost("Walker", marker.Position) then
			warn(`[DevTest] target for {name} was not created`)
		end
	end
end

local function playerBody(session: any): any
	for _, body in session.registry:all() do
		local controller = body.controller
		if controller.kind == "Player" and not controller.consciousnessId:find("DevTest") then
			return body
		end
	end
	return nil
end

local function melee(session: any, attacker: any, victim: any)
	if not attacker or not victim then
		print("[DevTest] no attacker or victim")
		return
	end
	local lease = session.handoff:grant(attacker.id)
	if lease then
		report(`{short(attacker.id)} attacks {short(victim.id)}`, session.combat:meleeAsAI(lease, victim.id))
	end
end

local function spawnFixtures(session: any, markers: Instance)
	for slot, case in CASES do
		local marker = markers:FindFirstChild(case.marker) :: BasePart
		local body = session:spawnHost(case.classId, marker.Position, case.options)
		if body then
			body.handle:SetAttribute("TestSlot", slot)
			if case.controlled then
				-- A stand-in controller, so the body counts as occupied.
				session.registry:assignPlayer(body.id, "DevTest:Occupant")
			end
		else
			warn(`[DevTest] host for {case.marker} was not created`)
		end
	end
	spawnTargets(session, markers)
end

local function nearestArmedAI(session: any): any
	local you = playerBody(session)
	return you
		and nearest(session, you, function(body)
			return body.controller.kind == "AI" and body.state.equipped ~= nil
		end)
end

-- A wall between the northern spawns and the survivors, to force a new route.
local function toggleBarricade()
	local old = workspace:FindFirstChild(BARRICADE_NAME)
	if old then
		old:Destroy()
		print("[DevTest] barricade removed")
		return
	end
	local part = Instance.new("Part")
	part.Name = BARRICADE_NAME
	part.Size = Vector3.new(40, 8, 2)
	part.CFrame = CFrame.new(0, 4, -18)
	part.Anchored = true
	part.Color = Color3.fromRGB(120, 100, 80)
	part.Parent = workspace
	print("[DevTest] barricade placed")
end

local mode = "Fixtures"
local environment: any -- set before anything runs

local function encounterModule(): any
	return (require :: any)(ServerScriptService.LastHostServer.Encounter)
end

local function placeEncounter(session: any): boolean
	for key, value in environment.ai do
		session.settings[key] = value -- after a stress preset
	end
	return encounterModule().start(session, environment)
end

-- On request, in a session whose player is already playing.
local function startEncounter(session: any)
	session.ai:setEnabled(false)
	session:clearNpcs()
	session.mission:reset()
	if placeEncounter(session) then
		session:begin()
	end
end

-- Stress presets --------------------------------------------------------------------------

local PRESETS = { 8, 24, 40, 60, 80, 100 }
local STRESS_MODES = {
	{ name = "Budgeted", text = "records under the normal limits" },
	{ name = "Rigs", text = "a rig for every record, normal thinking limits" },
	{ name = "Active", text = "a rig and full-rate AI for every record" },
}
local FAR = 10000
local LAST_SECONDS = 10
local stressPreset, stressMode = 1, 1

local function describeStress()
	local chosen = STRESS_MODES[stressMode]
	print(`[DevTest] stress preset: {PRESETS[stressPreset]} infected, {chosen.name}: {chosen.text}`)
end

-- The map's own places first, then more around them.
local function stressStarts(count: number): { any }
	local starts: { any } = {}
	local bounds = environment.space.bounds
	for index = 1, count do
		local base = environment.infected[(index - 1) % #environment.infected + 1]
		local round = (index - 1) // #environment.infected
		local angle, away = round * 2.4, 1.5 * math.sqrt(round)
		local start = table.clone(base)
		start.position = Vector3.new(
			math.clamp(base.position.X + math.cos(angle) * away, bounds.minX, bounds.maxX),
			base.position.Y,
			math.clamp(base.position.Z + math.sin(angle) * away, bounds.minZ, bounds.maxZ)
		)
		table.insert(starts, start)
	end
	return starts
end

local function printPopulation(session: any)
	local ai = session.ai:stats()
	local line = `full={ai.full} reduced={ai.reduced} paths={ai.paths} corpses={ai.corpses}`
	if session.population then
		local count = session.population:counts()
		line = `records={count.total} rigs={count.active} waiting={count.dormant} dead={count.dead} {line}`
	end
	print(`[DevTest] population: {line}`)
end

local function startStress(session: any)
	local count = math.min(PRESETS[stressPreset], Config.population.stressLimit)
	local name = STRESS_MODES[stressMode].name
	for key, value in environment.ai do
		session.settings[key] = value
	end
	local settings: any = table.clone(Config.population)
	if name ~= "Budgeted" then
		warn(`[DevTest] population limits raised to {count} rigs for this session`)
		session.settings.maxZombies = count
		settings.activateDistance, settings.deactivateDistance = FAR, FAR
	end
	if name == "Active" then
		local perUpdate = count * session.settings.updateInterval / session.settings.thinkInterval
		session.settings.maxFull = count
		session.settings.maxThinksPerUpdate = math.ceil(perUpdate)
		session.settings.dormantDistance = FAR
	end
	session.ai:setEnabled(false)
	session.mission:reset() -- a stress run has no clock and no end
	session:clearNpcs()
	local ready = encounterModule().fill(session, session:startPopulation(stressStarts(count), settings))
	session.ai:setEnabled(true)
	describeStress()
	print(`[DevTest] stress {if ready then "running" else "has no rigs"}`)
	printPopulation(session)
end

local function kill(body: any)
	local humanoid = body and (body.handle :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
		print(`[DevTest] killed {short(body.id)}`)
	else
		print("[DevTest] nobody to kill")
	end
end

-- Takes every AI human out of play except the listed fixture slots. Z restores them.
local function disableHosts(session: any, keep: { number })
	for _, body in session.registry:all() do
		local slot = (body.handle :: Model):GetAttribute("TestSlot")
		if body.controller.kind == "AI" and not isInfected(body) and not table.find(keep, slot :: any) then
			session.handoff:revoke(body.id)
			session.registry:markUnavailable(body.id, "Disabled")
		end
	end
end

-- Fails and restarts the run five times while rigs of the old one are still loading.
local function restartCycles(lifecycle: any, player: Player)
	for cycle = 1, 5 do
		local session = lifecycle.session
		task.spawn(placeEncounter, session) -- still running when the session is replaced
		task.wait(0.1)
		session.possession:fail(session._consciousnessOf[player], "EmergencyExpired")
		task.wait(0.6)
		local first = lifecycle:request(player, { sessionId = session.id })
		local second = lifecycle:request(player, { sessionId = session.id })
		local deadline = os.clock() + 60
		while lifecycle:state() == "Starting" and os.clock() < deadline do
			task.wait(0.1)
		end
		task.wait(2) -- time for anything stale to show up
		local folders, rigs = 0, 0
		for _, child in workspace:GetChildren() do
			if child.Name == "Hosts" then
				folders += 1
				rigs += #child:GetChildren()
			end
		end
		print(
			`[DevTest] restart {cycle}: {first or "accepted"}, repeat {second or "ACCEPTED TWICE"},`
				.. ` state={lifecycle:state()} folders={folders} rigs={rigs} bodies={#lifecycle.session.registry:all()}`
		)
	end
end

local rebuilding = false
-- Spawning yields, so a second key press must not start a second set.
local function rebuild(build: () -> ())
	if rebuilding then
		return
	end
	rebuilding = true
	local ok, err = pcall(build)
	rebuilding = false
	if not ok then
		warn(`[DevTest] {err}`)
	end
end

local COMMANDS: { [string]: (session: any, markers: Instance, lifecycle: any, player: Player) -> () } = {
	KillPlayer = function(session)
		kill(playerBody(session))
	end,
	KillPlayerOnCooldown = function(session, _, _, player)
		local who = session.possession._consciousnesses[session._consciousnessOf[player]]
		who.cooldownEndsAt = os.clock() + 6
		kill(playerBody(session))
	end,
	KillPlayerAlone = function(session)
		disableHosts(session, {})
		kill(playerBody(session))
	end,
	KillPlayerUnreachable = function(session)
		disableHosts(session, { 2, 3 }) -- only the far and the walled-off host remain
		kill(playerBody(session))
	end,
	KillPlayerThenHost = function(session)
		local you = playerBody(session)
		local target = you
			and nearest(session, you, function(body)
				return body.controller.kind == "AI" and not isInfected(body)
			end)
		kill(you)
		task.wait(1.2)
		kill(target)
	end,
	DuplicateDeaths = function(session)
		local you = playerBody(session)
		kill(you)
		if you then
			for _ = 1, 5 do
				task.wait(0.4)
				session.possession:bodyLost(you.id, "Dead")
			end
			print("[DevTest] five more death reports sent; the countdown must not have moved")
		end
	end,
	FailNextAttach = function(session)
		local engine = session.possession._deps.engine
		local attach = engine.attach
		engine.attach = function()
			engine.attach = attach
			error("DevTest: ownership refused once")
		end
		kill(playerBody(session))
	end,
	RestartCycles = function(_, _, lifecycle, player)
		rebuild(function()
			restartCycles(lifecycle, player)
		end)
	end,
	MissionLastSeconds = function(session)
		session.mission:skipTo(LAST_SECONDS)
		session.possession:broadcast("Mission")
		print(`[DevTest] mission {session.mission.state}, {session.mission:summary().remaining} s left`)
	end,
	MissionClearAll = function(session)
		-- Records without a rig cannot be hit, so they are marked dead directly.
		for _, record in if session.population then session.population:records() else {} do
			if record.tier == "Dormant" then
				record.tier, record.health = "Dead", 0
			end
		end
		for _, body in session.registry:all() do
			if isInfected(body) and body.state.health > 0 then
				kill(body)
			end
		end
	end,
	StressPreset = function()
		stressPreset = stressPreset % #PRESETS + 1
		describeStress()
	end,
	StressMode = function()
		stressMode = stressMode % #STRESS_MODES + 1
		describeStress()
	end,
	StressStart = function(session)
		rebuild(function()
			startStress(session)
		end)
	end,
	Encounter = function(session)
		rebuild(function()
			mode = "Encounter"
			startEncounter(session)
			print("[DevTest] encounter started")
		end)
	end,
	Fixtures = function(session, markers)
		rebuild(function()
			mode = "Fixtures"
			session.ai:setEnabled(false)
			session.mission:reset()
			session:clearNpcs()
			spawnFixtures(session, markers)
			print("[DevTest] fixtures restored, AI frozen")
		end)
	end,
	ToggleAI = function(session)
		session.ai:setEnabled(not session.ai:isEnabled())
		print(`[DevTest] AI {if session.ai:isEnabled() then "running" else "frozen"}`)
	end,
	Barricade = toggleBarricade,
	KillNearestAI = function(session)
		local you = playerBody(session)
		local victim = you
			and nearest(session, you, function(body)
				return body.controller.kind == "AI"
			end)
		if victim then
			kill(victim)
		end
	end,
	EmptyMagazine = function(session)
		local body = nearestArmedAI(session)
		if body then
			body.state.ammo[body.state.equipped] = 0
			body.state.version += 1
			print(`[DevTest] emptied magazine of {short(body.id)}`)
		end
	end,
	DrainAmmo = function(session)
		local body = nearestArmedAI(session)
		if body then
			for name in body.state.ammo do
				body.state.ammo[name] = 0
				body.state.reserve[name] = 0
			end
			body.state.version += 1
			print(`[DevTest] drained all ammunition of {short(body.id)}`)
		end
	end,
	AIStatus = function(session)
		printPopulation(session)
		for _, body in session.registry:all() do
			local agent = session.ai:agent(body.id)
			if agent then
				local target = if agent.targetId then short(agent.targetId) else "-"
				print(
					`  {short(body.id)} {body.classId} {agent.state} {if agent.full then "full" else "reduced"}`
						.. ` target={target} hp={body.state.health}`
				)
			end
		end
	end,
	ResetTargets = spawnTargets,
	InfectedAttacksPlayer = function(session)
		local victim = playerBody(session)
		melee(session, victim and nearest(session, victim, isInfected), victim)
	end,
	InfectedAttacksAI = function(session)
		local you = playerBody(session)
		local victim = you
			and nearest(session, you, function(body)
				return not isInfected(body) and body.controller.kind == "AI"
			end)
		melee(session, victim and nearest(session, victim, isInfected), victim)
	end,
	AIShoots = function(session)
		for _, body in session.registry:all() do
			if body.controller.kind == "AI" and body.state.equipped and body.state.health > 0 then
				local target = nearest(session, body, isInfected)
				local at = target and position(target)
				local lease = session.handoff:grant(body.id)
				if at and lease then
					report(
						`AI {short(body.id)} shoots {short(target.id)}`,
						session.combat:fireAsAI(lease, { x = at.X, y = at.Y, z = at.Z })
					)
					return
				end
			end
		end
		print("[DevTest] no armed AI host")
	end,
}

-- Whether a new session holds the encounter instead of the fixtures.
function DevTest.startsEncounter(): boolean
	return mode == "Encounter" or not environment.markers
end

-- Fills one session. Called for the first run and after every restart. Yields.
function DevTest.populate(session: any, place: any): boolean
	environment = place
	assert(RunService:IsStudio(), "DevTest must not run outside Studio")

	session.onEvent = function(_, event)
		if event.type == "Snapshot" or event.type == "Targets" then
			return
		end
		print(
			`[DevTest] {event.type} {event.code or ""} request={event.requestId or "-"} phase={event.phase}`
		)
		if event.type ~= "TransferRejected" then
			dump(session)
		end
	end
	session.onDamage = function(damage)
		print(
			`[DevTest] damage {short(damage.attackerId)} -> {short(damage.targetId)}`
				.. ` base={damage.base} x{damage.multiplier} = {damage.applied} hp={damage.health}`
		)
	end

	if DevTest.startsEncounter() then
		return placeEncounter(session) -- begins once the client is ready, as in the game
	end
	spawnFixtures(session, environment.markers)
	print(`[DevTest] fixtures ready, session {session.id:sub(1, 8)}`)
	return true
end

-- Once per server.
function DevTest.install(lifecycle: any, place: any)
	environment = place
	local markers: Instance? = environment.markers
	local remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE_NAME
	remote.OnServerEvent:Connect(function(player: Player, command: any)
		local run = if type(command) == "string" then COMMANDS[command] else nil
		if not run or not lifecycle.session then
			return
		elseif not markers and (command == "Fixtures" or command == "ResetTargets") then
			print(`[DevTest] {command} needs the technical arena`)
			return
		end
		run(lifecycle.session, markers :: any, lifecycle, player)
	end)
	remote.Parent = ReplicatedStorage
	print("[DevTest] ready: 1-5 possess, 0 start, P replay, B burst, N targets, H J K attacks")
	print(
		"[DevTest] survival: 6 die, 7 on cooldown, 8 alone, 9 unreachable, - target dies, = repeated deaths"
	)
	print("[DevTest] survival: [ ownership refused once, ] late request, ; five restarts")
	print("[DevTest] mission: \\ last 10 seconds, E defeat every infected")
	print("[DevTest] stress: . next preset (8 to 100), , next mode, ' start; F shows the counts")
	print("[DevTest] AI: M encounter, Z fixtures, T freeze, G barricade, L kill, Y empty, U drain, F status")
end

return DevTest
