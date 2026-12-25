--!strict
--[[
	Studio-only test bench with two modes. Fixtures (the start): one host per possession
	case and stationary infected targets, with AI frozen. Encounter: the live fight the
	main build runs. Shooting uses the ordinary request path. The one extra remote is
	created here at run time, so it cannot exist in the main build.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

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

local COMMANDS: { [string]: (session: any, markers: Instance) -> () } = {
	Encounter = function(session)
		rebuild(function()
			local encounter = (require :: any)(ServerScriptService.LastHostServer.Encounter)
			session:clearNpcs()
			session.ai:setEnabled(true)
			encounter.start(session)
			print("[DevTest] encounter started")
		end)
	end,
	Fixtures = function(session, markers)
		rebuild(function()
			session.ai:setEnabled(false)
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
			local humanoid = (victim.handle :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
			humanoid.Health = 0
			print(`[DevTest] killed {short(victim.id)}`)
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
		local stats = session.ai:stats()
		print(
			`[DevTest] agents={stats.agents} paths={stats.paths} noises={stats.noises} corpses={stats.corpses}`
		)
		for _, body in session.registry:all() do
			local agent = session.ai:agent(body.id)
			if agent then
				local target = if agent.targetId then short(agent.targetId) else "-"
				print(
					`  {short(body.id)} {body.classId} {agent.state} target={target} hp={body.state.health}`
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

function DevTest.start(session: any, markers: Instance)
	assert(RunService:IsStudio(), "DevTest must not run outside Studio")

	session.onEvent = function(_, event)
		if event.type == "Snapshot" or event.type == "Targets" then
			return
		end
		print(`[DevTest] {event.type} {event.code or ""} request={event.requestId or "-"}`)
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

	local remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE_NAME
	remote.OnServerEvent:Connect(function(_, command: any)
		local run = if type(command) == "string" then COMMANDS[command] else nil
		if run then
			run(session, markers)
		end
	end)
	remote.Parent = ReplicatedStorage

	session.ai:setEnabled(false) -- fixtures stay still until the encounter is started
	spawnFixtures(session, markers)
	print("[DevTest] ready: 1-5 possess, 0 start, P replay, B burst, N targets, H J K attacks")
	print("[DevTest] AI: M encounter, Z fixtures, T freeze, G barricade, L kill, Y empty, U drain, F status")
end

return DevTest
