--!strict
-- Central configuration. Gameplay numbers are provisional drafts from the master handoff.
-- Each task adds only the values it uses.

local Config = {
	projectName = "LAST HOST",
	candidateId = "P2-COMBAT-01",
	-- Confirmed creator decision: standard R15 humans and regular infected.
	requiredRig = "R15",
	-- Isolated test fixture: no DataStores, products or live services.
	isTestFixture = true,
	useDataStores = false,

	possession = {
		range = 100, -- studs, root to root
		cooldown = 6, -- seconds, starts when a transfer commits
		requireLineOfSight = true,
		pendingTimeout = 3, -- seconds a validated transfer may wait before commit
		requestBurst = 5, -- token bucket size
		requestsPerSecond = 2, -- token refill rate
		queryBurst = 6, -- sync and eligibility queries
		queriesPerSecond = 4,
		recoveryAttempts = 3, -- after a failed rollback
	},

	-- Client behavior, in seconds. The server enforces nothing here.
	control = {
		targetingTimeout = 3, -- master handoff draft: assisted targeting up to 3 s
		targetRefresh = 0.5,
		requestTimeout = 3,
		syncRetry = 1,
		idleSyncRetry = 3, -- while no body is controlled
		mismatchGrace = 1.5, -- character and confirmed body may differ this long
		transitionDuration = 0.6,
		transitionWait = 2, -- for the new body to replicate
		maxCameraHold = 4,
	},

	-- Drafts from UI_AUDIO_DIRECTION and ART_DIRECTION; tune in Studio.
	presentation = {
		fieldOfView = 70,
		shoulderOffset = 1.75,
		minZoom = 6,
		maxZoom = 16,
		-- Roblox default R15 animations, see ASSET_MANIFEST.md.
		animations = {
			idle = "rbxassetid://507766388",
			walk = "rbxassetid://507777826",
			run = "rbxassetid://507767714",
			jump = "rbxassetid://507765000",
			fall = "rbxassetid://507767968",
		},
	},

	startingClass = "PoliceOfficer",
	-- Every rig type. Health, loadouts and attack values are provisional drafts.
	hostClasses = {
		Civilian = { maxHealth = 80, faction = "Human", possessable = true, equipment = {} },
		PoliceOfficer = { maxHealth = 100, faction = "Human", possessable = true, equipment = { "Pistol" } },
		Soldier = { maxHealth = 150, faction = "Human", possessable = true, equipment = { "AssaultRifle" } },
		Walker = {
			maxHealth = 100,
			faction = "Infected",
			possessable = false,
			equipment = {},
			attack = { damage = 10, interval = 1.2, range = 6 },
		},
	} :: { [string]: HostClass },

	-- Provisional weapon values. Ammunition counts are per body.
	weapons = {
		Pistol = {
			magazine = 12,
			reserve = 48,
			damage = 25,
			pellets = 1,
			spreadDegrees = 1,
			fireInterval = 0.25,
			automatic = false,
			reloadTime = 1.4,
			range = 200,
			recoil = 1.2, -- degrees of camera kick
		},
		AssaultRifle = {
			magazine = 30,
			reserve = 90,
			damage = 18,
			pellets = 1,
			spreadDegrees = 2,
			fireInterval = 0.12,
			automatic = true,
			reloadTime = 2.2,
			range = 300,
			recoil = 0.6,
		},
		Shotgun = {
			magazine = 6,
			reserve = 24,
			damage = 12, -- per pellet
			pellets = 8,
			spreadDegrees = 6,
			fireInterval = 0.9,
			automatic = false,
			reloadTime = 2.6,
			range = 80,
			recoil = 3,
		},
	} :: { [string]: Weapon },

	combat = {
		-- Damage multipliers by who controls the human when damage lands.
		playerHumanToInfected = 1,
		infectedToPlayerHuman = 1,
		aiHumanToInfected = 0.15,
		infectedToAiHuman = 0.2,
		requestBurst = 20,
		requestsPerSecond = 14,
		cadenceTolerance = 0.06, -- seconds a shot may arrive early through network jitter
		switchTime = 0.35,
		updateInterval = 0.1,
		shotHeight = 1.5, -- shot origin above the root part
		maxAimDistance = 5000,
		unansweredTimeout = 1.5, -- client only
	},

	fixture = {
		name = "TestFixture",
		spawnName = "SafeSpawn",
		markerFolderName = "Markers",
		markerNames = {
			"Human_Open_A", -- near, clear line of sight
			"Human_Open_B", -- far, beyond transfer range from spawn
			"Human_Occluded", -- behind the tall wall
			"Human_Unavailable", -- near, clear; test host is not available
			"Human_Controlled", -- near, clear; test host already has a controller
			"Zombie_North",
			"Zombie_East",
			"Zombie_Near", -- within melee range of Human_Open_A
		},
	},
}

export type HostClass = {
	maxHealth: number,
	faction: "Human" | "Infected",
	possessable: boolean,
	equipment: { string },
	attack: { damage: number, interval: number, range: number }?,
}

export type Weapon = {
	magazine: number,
	reserve: number,
	damage: number,
	pellets: number,
	spreadDegrees: number,
	fireInterval: number,
	automatic: boolean,
	reloadTime: number,
	range: number,
	recoil: number,
}

return table.freeze(Config)
