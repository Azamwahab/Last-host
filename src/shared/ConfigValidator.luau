--!strict
-- Pure validation: no Roblox APIs, so it can run under Lune.

local ConfigValidator = {}

local function isNonEmptyString(value: any): boolean
	return type(value) == "string" and value ~= ""
end

local function isPositive(value: any): boolean
	return type(value) == "number" and value > 0 and value < math.huge
end

function ConfigValidator.validate(config: any): { string }
	local errors: { string } = {}

	local function check(condition: boolean, message: string)
		if not condition then
			table.insert(errors, message)
		end
	end

	if type(config) ~= "table" then
		return { "config must be a table" }
	end

	check(isNonEmptyString(config.projectName), "projectName must be a non-empty string")
	check(isNonEmptyString(config.candidateId), "candidateId must be a non-empty string")
	check(config.requiredRig == "R15", "requiredRig must be R15")
	check(config.isTestFixture == true, "isTestFixture must be true in the foundation build")
	check(config.useDataStores == false, "useDataStores must be false in the foundation build")

	local possession = config.possession
	if type(possession) ~= "table" then
		table.insert(errors, "possession must be a table")
	else
		for _, key in
			{
				"range",
				"cooldown",
				"pendingTimeout",
				"requestBurst",
				"requestsPerSecond",
				"queryBurst",
				"queriesPerSecond",
				"recoveryAttempts",
				"emergencyWindow",
				"emergencyRange",
			}
		do
			check(isPositive(possession[key]), `possession.{key} must be a positive number`)
		end
		check(
			type(possession.requireLineOfSight) == "boolean",
			"possession.requireLineOfSight must be a boolean"
		)
	end

	local control = config.control
	if type(control) ~= "table" then
		table.insert(errors, "control must be a table")
	else
		for _, key in
			{
				"targetingTimeout",
				"targetRefresh",
				"requestTimeout",
				"syncRetry",
				"idleSyncRetry",
				"emergencySyncRetry",
				"emergencyRequestTimeout",
				"deathSyncDelay",
				"restartTimeout",
				"mismatchGrace",
				"transitionDuration",
				"transitionWait",
				"maxCameraHold",
			}
		do
			check(isPositive(control[key]), `control.{key} must be a positive number`)
		end
	end

	local run = config.run
	if type(run) ~= "table" then
		table.insert(errors, "run must be a table")
	else
		for _, key in { "restartInterval", "startTimeout", "contributionShare" } do
			check(isPositive(run[key]), `run.{key} must be a positive number`)
		end
	end

	local weapons = config.weapons
	if type(weapons) ~= "table" then
		table.insert(errors, "weapons must be a table")
	else
		for name, weapon in weapons do
			for _, key in
				{ "magazine", "reserve", "damage", "pellets", "fireInterval", "reloadTime", "range" }
			do
				check(isPositive(weapon[key]), `weapons.{name}.{key} must be a positive number`)
			end
			check(type(weapon.automatic) == "boolean", `weapons.{name}.automatic must be a boolean`)
		end
	end

	local combat = config.combat
	if type(combat) ~= "table" then
		table.insert(errors, "combat must be a table")
	else
		for _, key in
			{ "playerHumanToInfected", "infectedToPlayerHuman", "aiHumanToInfected", "infectedToAiHuman" }
		do
			local value = combat[key]
			check(
				type(value) == "number" and value >= 0 and value <= 1,
				`combat.{key} must be between 0 and 1`
			)
		end
		for _, key in { "requestBurst", "requestsPerSecond", "updateInterval", "maxAimDistance" } do
			check(isPositive(combat[key]), `combat.{key} must be a positive number`)
		end
	end

	local ai = config.ai
	if
		type(ai) ~= "table"
		or type(ai.nav) ~= "table"
		or type(ai.walker) ~= "table"
		or type(ai.human) ~= "table"
	then
		table.insert(errors, "ai, ai.nav, ai.walker and ai.human must be tables")
	else
		local groups: { [string]: { [string]: any } } =
			{ ai = ai, ["ai.nav"] = ai.nav, ["ai.walker"] = ai.walker, ["ai.human"] = ai.human }
		for name, group in groups do
			for key, value in group do
				if type(value) ~= "table" then
					check(isPositive(value), `{name}.{key} must be a positive number`)
				end
			end
		end
		check(ai.walker.chaseSpeed < ai.playerWalkSpeed, "walkers must be slower than a player host")
	end

	local classes = config.hostClasses
	if type(classes) ~= "table" then
		table.insert(errors, "hostClasses must be a table")
	else
		check(classes[config.startingClass] ~= nil, "startingClass must name a host class")
		for name, class in classes do
			check(isPositive(class.maxHealth), `hostClasses.{name}.maxHealth must be a positive number`)
			check(type(class.possessable) == "boolean", `hostClasses.{name}.possessable must be a boolean`)
			check(
				class.faction == "Human" or class.faction == "Infected",
				`hostClasses.{name}.faction must be Human or Infected`
			)
			for _, item in class.equipment or {} do
				check(
					type(config.weapons) == "table" and config.weapons[item] ~= nil,
					`hostClasses.{name} has unknown equipment {item}`
				)
			end
		end
	end

	local fixture = config.fixture
	if type(fixture) ~= "table" then
		table.insert(errors, "fixture must be a table")
		return errors
	end

	check(isNonEmptyString(fixture.name), "fixture.name must be a non-empty string")
	check(isNonEmptyString(fixture.spawnName), "fixture.spawnName must be a non-empty string")
	check(isNonEmptyString(fixture.markerFolderName), "fixture.markerFolderName must be a non-empty string")

	if type(fixture.markerNames) ~= "table" or #fixture.markerNames == 0 then
		table.insert(errors, "fixture.markerNames must be a non-empty list")
		return errors
	end

	local seen: { [string]: boolean } = {}
	for _, name in fixture.markerNames do
		if not isNonEmptyString(name) then
			table.insert(errors, "marker names must be non-empty strings")
		elseif seen[name] then
			table.insert(errors, "duplicate marker name: " .. name)
		else
			seen[name] = true
		end
	end

	return errors
end

return ConfigValidator
