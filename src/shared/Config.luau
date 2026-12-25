--!strict
-- Central configuration. Gameplay numbers are provisional drafts from the master handoff.
-- Each task adds only the values it uses.

local Config = {
	projectName = "LAST HOST",
	candidateId = "P2-SURVIVAL-01",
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
		-- Provisional: one window per controlled-body death, no charge limit.
		emergencyWindow = 3, -- seconds, decided by the server alone
		emergencyRange = 100, -- studs from where the host died; line of sight is always required
	},

	-- One playable run of the fixed encounter.
	run = {
		restartInterval = 0.5, -- seconds between restart requests from one player
		startTimeout = 45, -- a run that has not loaded by then fails instead of hanging
		contributionShare = 0.25, -- of max health a player must deal for credit, unless they land the kill
	},

	-- Client behavior, in seconds. The server enforces nothing here.
	control = {
		targetingTimeout = 3, -- master handoff draft: assisted targeting up to 3 s
		targetRefresh = 0.5,
		requestTimeout = 3,
		syncRetry = 1,
		idleSyncRetry = 3, -- while no body is controlled
		emergencySyncRetry = 1, -- while disembodied after a death
		emergencyRequestTimeout = 1,
		deathSyncDelay = 0.5, -- the host looks dead but the server has said nothing
		restartTimeout = 8,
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
		turnDuration = 0.25, -- emergency view turning to an off-screen candidate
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

	-- Provisional AI values. Speeds are studs per second, times are seconds.
	ai = {
		updateInterval = 0.1,
		thinkInterval = 0.4,
		maxThinksPerUpdate = 6,
		dormantInterval = 2,
		dormantDistance = 150, -- from every player
		sightChecks = 4, -- nearest candidates tested for sight per decision
		maxConcurrentPaths = 3,
		maxPathsPerUpdate = 2,
		separationRadius = 3.5,
		maxHumans = 10, -- living bodies; draft budgets, not measured device limits
		maxZombies = 24,
		maxCorpses = 10,
		corpseSeconds = 20,
		noiseSeconds = 4,
		maxNoises = 12,
		unreachableSeconds = 6,
		arenaRadius = 52, -- flee points stay inside the test arena
		playerWalkSpeed = 16, -- restored when a player takes a body
		nav = {
			arriveRadius = 3,
			waypointRadius = 2.5,
			replanInterval = 1,
			replanDistance = 8,
			clearInterval = 0.5,
			stuckSeconds = 1.5,
			stuckDistance = 1.5,
			maxStuck = 3,
			maxPathFailures = 3,
		},
		walker = {
			sightRange = 70,
			hearingRange = 100,
			wanderSpeed = 5,
			chaseSpeed = 9.5,
			wanderDelay = 3,
			wanderRadius = 12,
			windup = 0.6,
			recovery = 0.6,
			loseSightSeconds = 4,
			memorySeconds = 6, -- how long damage keeps drawing it
			damageForFullThreat = 20,
			switchMargin = 1.25, -- a new target must score this much higher
			weights = { proximity = 1, damage = 0.8, noise = 0.4 },
		},
		human = {
			sightRange = 50,
			walkSpeed = 10,
			fleeSpeed = 15,
			fleeDistance = 24,
			threatRadius = 14,
			retreatHealth = 0.35,
			outnumberedCount = 3, -- infected within threatRadius
			reactionTime = 0.5,
			engageRange = 40,
			preferredRange = 20,
			burst = 3,
			burstPause = 0.9,
			idleDelay = 3,
			patrolRadius = 8,
		},
	},

	-- Client-side NPC presentation limits, and the server's cap on NPC shot events.
	npcPresentation = {
		maxDistance = 150,
		maxAnimated = 20,
		maxAttackOutlines = 8,
		shotEventsPerSecond = 20,
		walkerAnimationRate = 0.75,
	},

	-- The live test-arena encounter. Walkers start far from the player spawn.
	encounter = {
		humans = {
			{ classId = "Soldier", position = { -6, 3, 16 } },
			{ classId = "PoliceOfficer", position = { 10, 3, 16 } },
			{ classId = "Civilian", position = { -20, 3, 0 } },
			{ classId = "Civilian", position = { 26, 3, -20 } },
		},
		walkers = {
			{ 0, 3, -50 },
			{ 12, 3, -48 },
			{ -12, 3, -46 },
			{ 50, 3, -30 },
			{ 48, 3, -18 },
			{ -48, 3, -38 },
			{ -40, 3, -12 },
			{ 30, 3, -44 },
		},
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
