--!strict
-- Foundation configuration only. Gameplay values are added by the task that uses them.
-- Draft balance numbers stay in the master handoff until their phase is authorized.

local Config = {
	projectName = "LAST HOST",
	candidateId = "P0-FOUNDATION-01",
	-- Confirmed creator decision: standard R15 humans and regular infected.
	requiredRig = "R15",
	-- P0 is an isolated test fixture: no DataStores, products or live services.
	isTestFixture = true,
	useDataStores = false,
	fixture = {
		name = "TestFixture",
		spawnName = "SafeSpawn",
		markerFolderName = "Markers",
		markerNames = {
			"Human_Open_A", -- near, clear line of sight
			"Human_Open_B", -- far, beyond the proposed transfer range from spawn
			"Human_Occluded", -- behind the tall wall
			"Zombie_North",
			"Zombie_East",
		},
	},
}

return table.freeze(Config)
