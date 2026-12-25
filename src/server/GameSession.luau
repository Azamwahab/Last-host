--!strict
-- Wires one session: registry, possession, players and engine signals. A session is never
-- reused; RunLifecycle replaces it.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AIHandoff = require("./Core/AIHandoff")
local Director = require("./Core/AI/Director")
local CombatService = require("./Core/CombatService")
local HostFactory = require("./Engine/HostFactory")
local HostRegistry = require("./Core/HostRegistry")
local RobloxAI = require("./Engine/RobloxAI")
local PossessionService = require("./Core/PossessionService")
local RobloxBodies = require("./Engine/RobloxBodies")
local RobloxCombat = require("./Engine/RobloxCombat")
local RunStats = require("./Core/RunStats")
local Vitals = require("./Core/Vitals")

local shared = ReplicatedStorage:WaitForChild("LastHostShared")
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
}

local RECONCILE_INTERVAL = 1
local HOST_GROUP = "LastHostHosts"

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
	-- Optional observer for test tools.
	onDamage: ((report: CombatService.DamageReport) -> ())?,
	_vitals: Vitals.Vitals,
	-- Optional observer for test tools.
	onEvent: ((consciousnessId: string, event: { [string]: any }) -> ())?,
	_hosts: Folder,
	_playerOf: { [string]: Player },
	_consciousnessOf: { [Player]: string },
	_connections: { RBXScriptConnection },
	_position: Vector3, -- where players start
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
function GameSession.new(id: string, position: Vector3): GameSession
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
	local stats = RunStats.new({
		registry = registry,
		factionOf = function(classId)
			local class = Config.hostClasses[classId]
			return class and class.faction
		end,
		contributionShare = Config.run.contributionShare,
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
		log = log,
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
		engine = RobloxAI.newEngine(hosts, combatEngine, bodyEngine, Config.ai.playerWalkSpeed, {
			controlled = PossessionProtocol.aiAttribute,
			phase = PossessionProtocol.phaseAttribute,
		}),
		settings = Config.ai,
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
			onDamage = nil,
			_vitals = vitals,
			onEvent = nil,
			_hosts = hosts,
			_playerOf = playerOf,
			_consciousnessOf = {},
			_connections = {},
			_position = position,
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
	every(Config.combat.updateInterval, function()
		possession:update()
		combat:update()
	end)
	every(Config.ai.updateInterval, function()
		director:update()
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

	local model = HostFactory.create(classId, health, class.maxHealth, position, self._hosts)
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

	local body = self:spawnHost(Config.startingClass, self._position, { starting = true })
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

-- Removes every body no player is using. For encounter restarts.
function GameSession.clearNpcs(self: GameSession)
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
