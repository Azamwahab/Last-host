--!strict
-- Wires one session: registry, possession, mission, players and engine signals. A session is
-- never reused; RunLifecycle replaces it.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AIHandoff = require("./Core/AIHandoff")
local Consciousness = require("./Core/Consciousness")
local Director = require("./Core/AI/Director")
local CombatService = require("./Core/CombatService")
local Environment = require("./Environment")
local HostFactory = require("./Engine/HostFactory")
local HostRegistry = require("./Core/HostRegistry")
local Migration = require("./Core/Migration")
local Mission = require("./Core/Mission")
local MovementGuard = require("./Core/MovementGuard")
local RobloxAI = require("./Engine/RobloxAI")
local Population = require("./Core/Population")
local PossessionService = require("./Core/PossessionService")
local RobloxBodies = require("./Engine/RobloxBodies")
local RobloxCombat = require("./Engine/RobloxCombat")
local RunStats = require("./Core/RunStats")
local Vitals = require("./Core/Vitals")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
local Appearance = require(shared:WaitForChild("Appearance"))
local CombatProtocol = require(shared:WaitForChild("CombatProtocol"))
local Config = require(shared:WaitForChild("Config"))
local PossessionProtocol = require(shared:WaitForChild("PossessionProtocol"))

export type HostOptions = {
	health: number?,
	infection: number?,
	ammo: { [string]: number }?,
	equipment: { string }?,
	unavailableReason: string?,
	starting: boolean?, -- a joining player's body is never refused by the AI budget
	facing: number?, -- degrees
	appearanceId: string?, -- otherwise the class's looks are used in turn
}

local RECONCILE_INTERVAL = 1
local HOST_GROUP = "LastHostHosts"
local RIG_HEIGHT = 3 -- of a standing R15 root above its floor
local CAMERA_SIDES = 6
local CAMERA_PITCH = math.rad(18)

local GameSession = {}
GameSession.__index = GameSession

type Fields = {
	id: string,
	registry: HostRegistry.HostRegistry,
	possession: PossessionService.PossessionService,
	handoff: AIHandoff.AIHandoff,
	combat: CombatService.CombatService,
	ai: Director.Director,
	stats: RunStats.RunStats,
	mission: Mission.Mission,
	population: Population.Population?,
	migration: Migration.Migration?,
	-- AI settings of this session alone; test tools may raise its limits.
	settings: any,
	-- Optional observer for test tools.
	onDamage: ((report: CombatService.DamageReport) -> ())?,
	_guard: MovementGuard.MovementGuard,
	_views: { Vector3 },
	_viewedAt: number,
	_placed: number, -- infected at the start of the mission, where there is no population
	_vitals: Vitals.Vitals,
	-- Optional observer for test tools.
	onEvent: ((consciousnessId: string, event: { [string]: any }) -> ())?,
	_hosts: Folder,
	_playerOf: { [string]: Player },
	_consciousnessOf: { [Player]: string },
	_connections: { RBXScriptConnection },
	_environment: Environment.Environment,
	_looks: { [string]: number }, -- how many bodies of each class were made
	_aborted: boolean,
	_closed: boolean,
}
export type GameSession = typeof(setmetatable({} :: Fields, GameSession))

local function log(message: string)
	warn(`[LastHost] {message}`)
end

-- Bodies pass through each other, so a crowd cannot seal a doorway. World geometry
-- still collides with them.
local function registerHostGroup()
	if not PhysicsService:IsCollisionGroupRegistered(HOST_GROUP) then
		PhysicsService:RegisterCollisionGroup(HOST_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(HOST_GROUP, HOST_GROUP, false)
end

local function joinHostGroup(model: Model)
	local function assignGroup(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = HOST_GROUP
		end
	end
	for _, item in model:GetDescendants() do
		assignGroup(item)
	end
	model.DescendantAdded:Connect(assignGroup)
end

-- Must not yield: the lifecycle swaps sessions in one step.
function GameSession.new(id: string, environment: Environment.Environment): GameSession
	local settings = table.clone(environment.ai)
	local remotes = ReplicatedStorage:WaitForChild(PossessionProtocol.folderName)
	local requestRemote = remotes:WaitForChild(PossessionProtocol.requestName) :: RemoteEvent
	local eventRemote = remotes:WaitForChild(PossessionProtocol.eventName) :: RemoteEvent
	local queryRemote = remotes:WaitForChild(PossessionProtocol.queryName) :: RemoteEvent

	local combatRequest = remotes:WaitForChild(CombatProtocol.requestName) :: RemoteEvent
	local combatEvent = remotes:WaitForChild(CombatProtocol.eventName) :: RemoteEvent

	local hosts = Instance.new("Folder")
	hosts.Name = PossessionProtocol.hostsFolderName
	hosts.Parent = workspace

	local registry = HostRegistry.new(id)
	local playerOf: { [string]: Player } = {}
	local self: GameSession

	registerHostGroup()
	local director: Director.Director
	local handoff = AIHandoff.new(registry, {
		start = function(body, lease)
			director:start(body, lease)
		end,
		stop = function(body)
			director:stop(body)
		end,
	}, log)
	local bodyEngine = RobloxBodies.newEngine(registry, function(consciousnessId)
		return playerOf[consciousnessId]
	end)
	-- A player's host is where the guard says, not always where its client says.
	local guard = MovementGuard.new(Config.movement)
	local attach, detach, anchor = bodyEngine.attach, bodyEngine.detach, bodyEngine.anchor
	bodyEngine.attach = function(consciousnessId, body)
		attach(consciousnessId, body)
		local at = anchor(body)
		if at then
			guard:trust(body.id, at.root, os.clock())
		end
	end
	bodyEngine.detach = function(body)
		guard:forget(body.id)
		detach(body)
	end
	bodyEngine.anchor = function(body): Consciousness.Anchor?
		local at = anchor(body)
		if not at or guard:observe(body.id, at.root, os.clock()) then
			return at
		end
		local last = guard:lastValid(body.id) or at.root
		return { root = last, eye = { x = last.x, y = last.y + at.eye.y - at.root.y, z = last.z } }
	end
	local function count(faction: string): number
		local living = 0
		for _, body in registry:all() do
			local class = Config.hostClasses[body.classId]
			if body.state.health > 0 and class and class.faction == faction then
				living += 1
			end
		end
		return living
	end
	local stats = RunStats.new({
		registry = registry,
		factionOf = function(classId)
			local class = Config.hostClasses[classId]
			return class and class.faction
		end,
		contributionShare = Config.run.contributionShare,
		survivors = function()
			return count("Human")
		end,
		now = os.clock,
	})
	local possession = PossessionService.new({
		stats = stats,
		registry = registry,
		handoff = handoff,
		engine = bodyEngine,
		settings = Config.possession,
		isClassPermitted = function(classId)
			local class = Config.hostClasses[classId]
			return class ~= nil and class.possessable
		end,
		now = os.clock,
		emit = function(consciousnessId, event)
			local player = playerOf[consciousnessId]
			if player then
				eventRemote:FireClient(player, event)
			end
			if self.onEvent then
				self.onEvent(consciousnessId, event)
			end
		end,
		mission = function()
			return self.mission:summary()
		end,
		isPlausible = function(body)
			local at = anchor(body)
			return at ~= nil and guard:observe(body.id, at.root, os.clock())
		end,
		log = log,
	})
	local mission = Mission.new({
		duration = Config.mission.duration,
		now = os.clock,
		standing = function()
			return possession:standing()
		end,
		infected = function()
			local population = self.population
			if population then
				local counts = population:counts()
				return { total = counts.total, left = counts.total - counts.dead }
			end
			return { total = self._placed, left = count("Infected") }
		end,
		ended = function(state, cause)
			if state == "Completed" then
				-- Nothing may hurt the host behind the result.
				director:setEnabled(false)
				possession:completeAll(cause)
			end
		end,
	})

	local vitals = Vitals.new({
		registry = registry,
		show = RobloxCombat.showHealth,
		died = function(bodyId)
			possession:bodyLost(bodyId, "Dead")
		end,
	})
	local random = Random.new()
	local combatEngine = RobloxCombat.newEngine(
		registry,
		bodyEngine,
		PossessionProtocol.bodyIdAttribute,
		Config.combat.shotHeight
	)
	local shotBudget, shotWindow = 0, 0
	local combat = CombatService.new({
		registry = registry,
		handoff = handoff,
		vitals = vitals,
		engine = combatEngine,
		settings = Config.combat,
		weapons = Config.weapons,
		classOf = function(classId)
			return Config.hostClasses[classId] :: any
		end,
		control = function(consciousnessId)
			return possession:control(consciousnessId)
		end,
		now = os.clock,
		random = function()
			return random:NextNumber()
		end,
		emit = function(consciousnessId, event)
			local player = playerOf[consciousnessId]
			if player then
				combatEvent:FireClient(player, event)
			end
		end,
		onShot = function(body, weaponId, shots)
			director:shot(body)
			if body.controller.kind ~= "AI" then
				return
			end
			-- Presentation only, and capped so a firefight cannot flood clients.
			local second = math.floor(os.clock())
			if second ~= shotWindow then
				shotWindow, shotBudget = second, Config.npcPresentation.shotEventsPerSecond
			end
			if shotBudget > 0 then
				shotBudget -= 1
				combatEvent:FireAllClients({
					type = "NpcShot",
					sessionId = id,
					bodyId = body.id,
					weapon = weaponId,
					shots = shots,
				})
			end
		end,
		onDamage = function(report)
			stats:damaged(report)
			director:damaged(report.attackerId, report.targetId, report.applied)
			if self.onDamage then
				self.onDamage(report)
			end
		end,
		log = log,
	})

	director = Director.new({
		registry = registry,
		handoff = handoff,
		combat = combat,
		engine = RobloxAI.newEngine(hosts, combatEngine, bodyEngine, settings.playerWalkSpeed, {
			controlled = PossessionProtocol.aiAttribute,
			phase = PossessionProtocol.phaseAttribute,
		}),
		settings = settings,
		space = environment.space,
		weapons = Config.weapons,
		classOf = function(classId)
			return Config.hostClasses[classId]
		end,
		now = os.clock,
		random = function()
			return random:NextNumber()
		end,
		observers = function()
			local positions = {}
			for _, player in playerOf do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local at = root.Position
					table.insert(positions, { x = at.X, y = at.Y, z = at.Z })
				end
			end
			return positions
		end,
		-- A body stays while a player's Character still points at it. That ends with a
		-- rescue or with the run, and the corpse is then removed like any other.
		keepCorpse = function(body)
			for _, player in playerOf do
				if player.Character == body.handle then
					return true
				end
			end
			return false
		end,
		removeBody = function(bodyId)
			self:removeBody(bodyId)
		end,
		log = log,
	})

	self = setmetatable(
		{
			id = id,
			registry = registry,
			possession = possession,
			handoff = handoff,
			combat = combat,
			ai = director,
			stats = stats,
			mission = mission,
			population = nil,
			migration = nil,
			settings = settings,
			onDamage = nil,
			_guard = guard,
			_views = {},
			_viewedAt = -1,
			_placed = 0,
			_vitals = vitals,
			onEvent = nil,
			_hosts = hosts,
			_playerOf = playerOf,
			_consciousnessOf = {},
			_connections = {},
			_environment = environment,
			_looks = {},
			_aborted = false,
			_closed = false,
		} :: Fields,
		GameSession
	)

	-- The sender decides whose consciousness acts; the payload cannot.
	table.insert(
		self._connections,
		requestRemote.OnServerEvent:Connect(function(player: Player, request: any)
			local consciousnessId = self._consciousnessOf[player]
			if consciousnessId then
				possession:request(consciousnessId, request)
			end
		end)
	)
	table.insert(
		self._connections,
		queryRemote.OnServerEvent:Connect(function(player: Player, payload: any)
			local consciousnessId = self._consciousnessOf[player]
			if consciousnessId then
				possession:query(consciousnessId, payload)
			end
		end)
	)
	table.insert(
		self._connections,
		combatRequest.OnServerEvent:Connect(function(player: Player, payload: any)
			local consciousnessId = self._consciousnessOf[player]
			if consciousnessId then
				combat:request(consciousnessId, payload)
			end
		end)
	)
	-- Ends with the session: nothing runs after the wait that outlives it.
	local function every(interval: number, step: () -> ())
		task.spawn(function()
			while true do
				task.wait(interval)
				if self._closed then
					return
				end
				step()
			end
		end)
	end
	local toldAt, toldLeft = 0, 0
	every(Config.combat.updateInterval, function()
		possession:update() -- expired rescues first, the mission after them
		combat:update()
		for _, body in registry:all() do
			if body.controller.kind == "Player" then
				local at = anchor(body)
				if at then
					guard:observe(body.id, at.root, os.clock())
				end
			end
		end
		mission:update()
		if mission.state == "Running" then
			local left, since = mission:summary().infectedLeft, os.clock() - toldAt
			if
				since >= Config.mission.syncInterval
				or (left ~= toldLeft and since >= Config.mission.countInterval)
			then
				toldAt, toldLeft = os.clock(), left
				possession:broadcast("Mission")
			end
		end
	end)
	every(settings.updateInterval, function()
		director:update()
	end)
	every(Config.population.updateInterval, function()
		-- While the AI waits for the player, the population does not change either.
		if self.population and director:isEnabled() then
			if self.migration then
				self.migration:update(self.population:records())
			end
			self.population:update()
		end
	end)
	every(RECONCILE_INTERVAL, function()
		possession:reconcile()
	end)
	return self
end

-- Closed, or given up on. Nothing may be added to it any more.
function GameSession.isOver(self: GameSession): boolean
	return self._closed or self._aborted
end

-- Not a place to start a run in: over, or its mission has begun.
function GameSession.isSpent(self: GameSession): boolean
	return self:isOver() or self.mission.state ~= "Waiting"
end

-- The players can see and act: the infected start, and so does the clock. Only once.
function GameSession.begin(self: GameSession)
	if self:isOver() or self.mission.state ~= "Waiting" then
		return
	end
	self._placed = 0
	for _, body in self.registry:all() do
		if body.state.health > 0 and Config.hostClasses[body.classId].faction == "Infected" then
			self._placed += 1
		end
	end
	self.mission:start()
	self.stats:missionStarted()
	self.ai:setEnabled(true)
	self.possession:broadcast("Mission")
end

-- Whether this player's client sees and controls its host in this session.
function GameSession.isReady(self: GameSession, player: Player): boolean
	local consciousnessId = self._consciousnessOf[player]
	return consciousnessId ~= nil and self.possession:isReady(consciousnessId)
end

local function playerPositions(self: GameSession): { Vector3 }
	local positions: { Vector3 } = {}
	for _, player in self._playerOf do
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			table.insert(positions, head.Position)
		end
	end
	return positions
end

local function sightParams(self: GameSession): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self._hosts }
	params.IgnoreWater = true
	return params
end

--[[
	Where a player may be looking from: its host's head, and the places a third-person
	camera can take around it, as far as walls allow. The server does not know the camera
	and does not ask the client, so it assumes all of them. Kept for a moment, because many
	places are tested in a row.
]]
local function viewpoints(self: GameSession): { Vector3 }
	if os.clock() - self._viewedAt < Config.population.updateInterval / 2 then
		return self._views
	end
	local params = sightParams(self)
	local reach = Config.presentation.maxZoom
	local list: { Vector3 } = {}
	for _, eye in playerPositions(self) do
		table.insert(list, eye)
		for index = 0, CAMERA_SIDES - 1 do
			local turn = CFrame.Angles(0, index / CAMERA_SIDES * 2 * math.pi, 0)
			local offset = (turn * CFrame.Angles(CAMERA_PITCH, 0, 0)).LookVector * reach
			local wall = workspace:Raycast(eye, offset, params)
			table.insert(list, if wall then wall.Position - offset.Unit else eye + offset)
		end
	end
	self._views, self._viewedAt = list, os.clock()
	return list
end

-- Whether any player could see something of an infected's size at this place.
local function isVisible(self: GameSession, point: Vector3): boolean
	local params = sightParams(self)
	for _, eye in viewpoints(self) do
		for _, height in { 1.5, -2 } do
			local target = point + Vector3.new(0, height, 0)
			if not workspace:Raycast(eye, target - eye, params) then
				return true
			end
		end
	end
	return false
end

local function toVector3(value: { x: number, y: number, z: number }): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function toVecs(list: { Vector3 }): { { x: number, y: number, z: number } }
	local result = {}
	for _, position in list do
		table.insert(result, { x = position.X, y = position.Y, z = position.Z })
	end
	return result
end

-- Nobody alive stands where a rig is about to appear.
local function isClear(self: GameSession, point: Vector3): boolean
	for _, body in self.registry:all() do
		local root = body.state.health > 0 and (body.handle :: Model):FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and (root.Position - point).Magnitude < Config.population.clearRadius
		then
			return false
		end
	end
	return true
end

-- On a kerb a record walks at the height between both sides; a rig stands on the ground.
local function onGround(self: GameSession, point: Vector3): Vector3
	local ground = workspace:Raycast(point, Vector3.new(0, -RIG_HEIGHT * 2, 0), sightParams(self))
	return if ground then ground.Position + Vector3.new(0, RIG_HEIGHT, 0) else point
end

--[[
	Places infected as records that receive rigs near the players. Replaces an earlier
	population of this session, whose rigs the caller must have cleared.
]]
function GameSession.startPopulation(
	self: GameSession,
	starts: { Environment.Start },
	settings: Population.Settings? -- test tools only
): Population.Population
	if self.population then
		self.population:close()
	end
	local spawns: { Population.Spawn } = {}
	for index, start in starts do
		local look = Appearance.pick(start.classId, index)
		local at = start.position
		table.insert(spawns, {
			position = { x = at.X, y = at.Y, z = at.Z },
			facing = start.facing,
			appearanceId = start.appearanceId or (if look then look.id else ""),
			group = start.group,
		})
	end
	local population: Population.Population
	population = Population.new({
		sessionId = self.id,
		settings = settings or Config.population,
		maxRigs = function()
			return self.settings.maxZombies
		end,
		now = os.clock,
		focus = function()
			local focus, fights = self.ai:alerts(), self.ai:fights()
			table.move(fights, 1, #fights, #focus + 1, focus)
			local players = playerPositions(self)
			local near = toVecs(if #players > 0 then players else { self._environment.spawn })
			return table.move(near, 1, #near, #focus + 1, focus)
		end,
		isVisible = function(point)
			return isVisible(self, toVector3(point))
		end,
		isClear = function(point)
			return isClear(self, toVector3(point))
		end,
		isBusy = function(bodyId)
			return self.ai:isEngaged(bodyId)
		end,
		read = function(bodyId)
			local body = self.registry:get(bodyId)
			local root = body and (body.handle :: Model):FindFirstChild("HumanoidRootPart")
			if not body or not root or not root:IsA("BasePart") then
				return nil
			end
			local at, look = root.Position, root.CFrame.LookVector
			return {
				position = { x = at.X, y = at.Y, z = at.Z },
				facing = math.deg(math.atan2(-look.X, -look.Z)),
				health = body.state.health,
			}
		end,
		create = function(record)
			task.spawn(function()
				local body = self:spawnHost("Walker", onGround(self, toVector3(record.position)), {
					health = record.health,
					facing = record.facing,
					appearanceId = record.appearanceId,
				})
				local wanted = population:created(record, if body then body.id else nil)
				if body and wanted then
					self.stats:giveCredit(body.id, record.credit)
				elseif body then
					self:removeBody(body.id)
				end
			end)
		end,
		release = function(record)
			local bodyId = record.bodyId
			if bodyId then
				record.credit = self.stats:takeCredit(bodyId)
				self:removeBody(bodyId)
			end
		end,
		log = log,
	}, spawns)
	self.population = population
	local streets = self._environment.streets
	self.migration = if streets
		then Migration.new({
			settings = Config.migration,
			streets = streets,
			now = os.clock,
			disturbances = function()
				return self.ai:alerts()
			end,
			players = function()
				return toVecs(playerPositions(self))
			end,
			isVisible = function(point)
				return isVisible(self, toVector3(point))
			end,
			canWalk = function(from, to)
				return RobloxAI.canWalk(self._hosts, toVector3(from), toVector3(to))
			end,
		})
		else nil
	return population
end

-- Yields while the rig is created. Returns nil on failure.
function GameSession.spawnHost(
	self: GameSession,
	classId: string,
	position: Vector3,
	options: HostOptions?
): HostRegistry.Body?
	local class = Config.hostClasses[classId]
	assert(class, `unknown host class {classId}`)
	local settings: HostOptions = options or {}
	local health = settings.health or class.maxHealth
	if self:isOver() then
		return nil
	end
	if not settings.starting and not self.ai:canSpawn(class.faction) then
		log(`{classId} not created: the {class.faction} budget is full`)
		return nil
	end

	local number = (self._looks[classId] or 0) + 1
	self._looks[classId] = number
	local look = if settings.appearanceId
		then Appearance.get(settings.appearanceId)
		else Appearance.pick(classId, number)
	if not look or look.classId ~= classId then
		log(`{classId} not created: no look {settings.appearanceId or "for this class"}`)
		return nil
	end

	local model = HostFactory.create({
		classId = classId,
		look = look,
		health = health,
		maxHealth = class.maxHealth,
		position = position,
		facing = settings.facing or 0,
		parent = self._hosts,
	})
	if not model then
		return nil
	end
	if self:isOver() then
		model:Destroy() -- the session ended while the rig was loading
		return nil
	end
	local equipment = settings.equipment or class.equipment
	local ammo, reserve = {}, {}
	for _, weaponId in equipment do
		local weapon = Config.weapons[weaponId]
		ammo[weaponId] = if settings.ammo and settings.ammo[weaponId]
			then settings.ammo[weaponId]
			else weapon.magazine
		reserve[weaponId] = weapon.reserve
	end
	local body, err = self.possession:addBody({
		classId = classId,
		handle = model,
		state = {
			health = health,
			maxHealth = class.maxHealth,
			infection = settings.infection or 0,
			ammo = ammo,
			reserve = reserve,
			equipment = equipment,
		},
		unavailableReason = settings.unavailableReason,
	}, true)
	if not body then
		log(`could not register {classId}: {err}`)
		model:Destroy()
		return nil
	end
	model:SetAttribute(PossessionProtocol.bodyIdAttribute, body.id)

	joinHostGroup(model)
	RobloxCombat.showWeapon(body)

	-- Without an explicit owner, a nearby client could be given an AI body's physics.
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.HealthChanged:Connect(function(newHealth)
		self._vitals:observe(body.id, newHealth)
	end)
	humanoid.Died:Connect(function()
		self.possession:bodyLost(body.id, "Dead")
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			self.possession:bodyLost(body.id, "Removed")
			self.stats:forgetBody(body.id)
		end
	end)
	-- Last: AI starts only once the rig, physics, weapon and connections are ready.
	self.handoff:grant(body.id)
	return body
end

-- Yields. Gives a player a consciousness and a starting body. Returns whether they are
-- playing; if not, their run has failed and the client offers a restart.
function GameSession.addPlayer(self: GameSession, player: Player): boolean
	if self._closed or self._consciousnessOf[player] then
		return false
	end
	local consciousness = self.possession:addConsciousness(player.UserId)
	local id = consciousness.id
	self._consciousnessOf[player] = id
	self._playerOf[id] = player
	self.possession:snapshot(id) -- moves a client over from the previous session

	local look = Appearance.pick(Config.startingClass, 1)
	local body = self:spawnHost(Config.startingClass, self._environment.spawn, {
		starting = true,
		facing = self._environment.spawnFacing,
		appearanceId = if look then look.id else nil,
	})
	if self._consciousnessOf[player] ~= id or player.Parent ~= Players then
		if body then
			self:removeBody(body.id) -- left while the rig was loading
		end
		return false
	end
	if body and self.possession:embody(id, body.id) then
		return true
	end
	log(`{player.Name} has no starting body`)
	if body then
		self:removeBody(body.id)
	end
	self.possession:fail(id, "StartFailed")
	return false
end

function GameSession.phaseOf(self: GameSession, player: Player): string?
	local consciousnessId = self._consciousnessOf[player]
	local control = consciousnessId and self.possession:control(consciousnessId)
	return if control then control.phase else nil
end

function GameSession.tell(self: GameSession, player: Player, event: { [string]: any })
	local consciousnessId = self._consciousnessOf[player]
	if consciousnessId then
		self.possession:tell(consciousnessId, event)
	end
end

function GameSession.removePlayer(self: GameSession, player: Player)
	local consciousnessId = self._consciousnessOf[player]
	if consciousnessId then
		self._consciousnessOf[player] = nil
		self._playerOf[consciousnessId] = nil
		self.possession:removeConsciousness(consciousnessId)
		self.combat:forget(consciousnessId)
	end
end

-- Takes a body out of the session and destroys its rig.
function GameSession.removeBody(self: GameSession, bodyId: string)
	local body = self.registry:get(bodyId)
	if body then
		local model = body.handle :: Model
		self.possession:bodyLost(bodyId, "Removed")
		self.stats:forgetBody(bodyId)
		model:Destroy()
	end
end

-- Removes every body no player is using, and the population records. For test tools.
function GameSession.clearNpcs(self: GameSession)
	if self.population then
		self.population:close()
		self.population, self.migration = nil, nil
	end
	for _, body in self.registry:all() do
		local used = false
		for _, player in self._playerOf do
			used = used or player.Character == body.handle
		end
		if not used then
			self:removeBody(body.id)
		end
	end
end

-- Gives up on a session that could not be set up: every player's run fails and the arena
-- is emptied, but the session still answers its players until it is replaced.
function GameSession.abort(self: GameSession, cause: string)
	if self:isOver() then
		return
	end
	self._aborted = true
	if self.population then
		self.population:close()
	end
	for id in table.clone(self._playerOf) do
		self.possession:fail(id, cause)
	end
	for _, body in self.registry:all() do
		self:removeBody(body.id)
	end
end

function GameSession.close(self: GameSession)
	if self._closed then
		return
	end
	self._closed = true
	if self.population then
		self.population:close()
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	-- The rigs must go even if an engine call on the way fails.
	local ok, err = pcall(function()
		self.possession:close()
	end)
	if not ok then
		log(`session close: {err}`)
	end
	self._hosts:Destroy()
	table.clear(self._playerOf)
	table.clear(self._consciousnessOf)
	self.onDamage, self.onEvent = nil, nil
end

return GameSession
