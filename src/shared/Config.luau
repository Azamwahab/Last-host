--!strict
-- Central configuration. Gameplay numbers are provisional drafts from the master handoff.
-- Each task adds only the values it uses.

local Config = {
	projectName = "LAST HOST",
	candidateId = "P1-CONTROL-01",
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
	-- maxHealth is the master handoff draft. Equipment and ammo are placeholders until P2-COMBAT-01.
	hostClasses = {
		Civilian = { maxHealth = 80, possessable = true, equipment = {}, ammo = {} },
		PoliceOfficer = {
			maxHealth = 100,
			possessable = true,
			equipment = { "Pistol" },
			ammo = { Pistol = 12 },
		},
		Soldier = {
			maxHealth = 150,
			possessable = true,
			equipment = { "AssaultRifle" },
			ammo = { AssaultRifle = 30 },
		},
	} :: { [string]: HostClass },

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
		},
	},
}

export type HostClass = {
	maxHealth: number,
	possessable: boolean,
	equipment: { string },
	ammo: { [string]: number },
}

return table.freeze(Config)
