--!strict
-- Wires one session: registry, possession, players and engine signals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AIHandoff = require("./Core/AIHandoff")
local CombatService = require("./Core/CombatService")
local HostFactory = require("./Engine/HostFactory")
local HostRegistry = require("./Core/HostRegistry")
local PossessionService = require("./Core/PossessionService")
local RobloxBodies = require("./Engine/RobloxBodies")
local RobloxCombat = require("./Engine/RobloxCombat")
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
}

local RECONCILE_INTERVAL = 1

local GameSession = {}
GameSession.__index = GameSession

type Fields = {
	id: string,
	registry: HostRegistry.HostRegistry,
	possession: PossessionService.PossessionService,
	handoff: AIHandoff.AIHandoff,
	combat: CombatService.CombatService,
	-- Optional observer for test tools.
	onDamage: ((report: CombatService.DamageReport) -> ())?,
	_vitals: Vitals.Vitals,
	-- Optional observer for test tools.
	onEvent: ((consciousnessId: string, event: { [string]: any }) -> ())?,
	_hosts: Folder,
	_playerOf: { [string]: Player },
	_consciousnessOf: { [Player]: string },
	_connections: { RBXScriptConnection },
	_closed: boolean,
}
export type GameSession = typeof(setmetatable({} :: Fields, GameSession))

local function log(message: string)
	warn(`[LastHost] {message}`)
end

function GameSession.new(id: string): GameSession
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

	local handoff = AIHandoff.new(registry, RobloxBodies.newIdleDriver(), log)
	local bodyEngine = RobloxBodies.newEngine(registry, function(consciousnessId)
		return playerOf[consciousnessId]
	end)
	local possession = PossessionService.new({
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
	local combat = CombatService.new({
		registry = registry,
		handoff = handoff,
		vitals = vitals,
		engine = RobloxCombat.newEngine(
			registry,
			bodyEngine,
			PossessionProtocol.bodyIdAttribute,
			Config.combat.shotHeight
		),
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
		onDamage = function(report)
			if self.onDamage then
				self.onDamage(report)
			end
		end,
		log = log,
	})

	self = setmetatable({
		id = id,
		registry = registry,
		possession = possession,
		handoff = handoff,
		combat = combat,
		onDamage = nil,
		_vitals = vitals,
		onEvent = nil,
		_hosts = hosts,
		_playerOf = playerOf,
		_consciousnessOf = {},
		_connections = {},
		_closed = false,
	} :: Fields, GameSession)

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
	task.spawn(function()
		while not self._closed do
			task.wait(Config.combat.updateInterval)
			combat:update()
		end
	end)
	task.spawn(function()
		while not self._closed do
			task.wait(RECONCILE_INTERVAL)
			possession:reconcile()
		end
	end)
	return self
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

	local model = HostFactory.create(classId, health, class.maxHealth, position, self._hosts)
	if not model then
		return nil
	end
	if self._closed then
		model:Destroy()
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
	})
	if not body then
		log(`could not register {classId}: {err}`)
		model:Destroy()
		return nil
	end
	model:SetAttribute(PossessionProtocol.bodyIdAttribute, body.id)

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
		end
	end)
	return body
end

-- Yields. Gives a joining player a consciousness and a starting body.
function GameSession.addPlayer(self: GameSession, player: Player, position: Vector3)
	if self._closed or self._consciousnessOf[player] then
		return
	end
	local consciousness = self.possession:addConsciousness(player.UserId)
	self._consciousnessOf[player] = consciousness.id
	self._playerOf[consciousness.id] = player

	local body = self:spawnHost(Config.startingClass, position)
	if not body then
		log(`{player.Name} has no starting body`)
		return
	end
	if player.Parent ~= Players then
		(body.handle :: Model):Destroy() -- left while the rig was loading
		return
	end
	if not self.possession:embody(consciousness.id, body.id) then
		log(`{player.Name} could not take the starting body`)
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

function GameSession.close(self: GameSession)
	if self._closed then
		return
	end
	self._closed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self.possession:close()
	self._hosts:Destroy()
end

return GameSession
