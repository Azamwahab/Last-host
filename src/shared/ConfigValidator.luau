--!strict
-- Pure validation: no Roblox APIs, so it can run under Lune.

local ConfigValidator = {}

local function isNonEmptyString(value: any): boolean
	return type(value) == "string" and value ~= ""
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

	local fixture = config.fixture
	if type(fixture) ~= "table" then
		table.insert(errors, "fixture must be a table")
		return errors
	end

	check(isNonEmptyString(fixture.name), "fixture.name must be a non-empty string")
	check(isNonEmptyString(fixture.spawnName), "fixture.spawnName must be a non-empty string")
	check(
		isNonEmptyString(fixture.markerFolderName),
		"fixture.markerFolderName must be a non-empty string"
	)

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
