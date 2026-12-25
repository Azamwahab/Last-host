local Config = require("../src/shared/Config")
local ConfigValidator = require("../src/shared/ConfigValidator")

local passed = 0
local function expect(condition: boolean, label: string)
	assert(condition, "FAILED: " .. label)
	passed += 1
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for k, v in value do
		result[k] = copy(v)
	end
	return result
end

local function rejects(mutate: (any) -> (), label: string)
	local config = copy(Config)
	mutate(config)
	expect(#ConfigValidator.validate(config) > 0, label)
end

expect(#ConfigValidator.validate(Config) == 0, "shipped config is valid")
expect(#ConfigValidator.validate(nil) > 0, "nil rejected")
rejects(function(c)
	c.requiredRig = "R6"
end, "R6 rejected")
rejects(function(c)
	c.useDataStores = true
end, "DataStores rejected")
rejects(function(c)
	c.isTestFixture = false
end, "non-test build rejected")
rejects(function(c)
	c.possession.range = 0 / 0
end, "NaN range rejected")
rejects(function(c)
	c.possession.cooldown = -1
end, "negative cooldown rejected")
rejects(function(c)
	c.possession.emergencyWindow = 0
end, "emergency without time rejected")
rejects(function(c)
	c.run = nil
end, "missing run settings rejected")
rejects(function(c)
	c.startingClass = "Missing"
end, "unknown starting class rejected")
rejects(function(c)
	c.control.requestTimeout = 0
end, "zero timeout rejected")
rejects(function(c)
	c.control = nil
end, "missing control rejected")
rejects(function(c)
	c.fixture = nil
end, "missing fixture rejected")
rejects(function(c)
	c.fixture.markerNames = {}
end, "empty markers rejected")
rejects(function(c)
	table.insert(c.fixture.markerNames, c.fixture.markerNames[1])
end, "duplicate marker rejected")
rejects(function(c)
	c.population = nil
end, "missing population rejected")
rejects(function(c)
	c.population.deactivateDistance = c.population.activateDistance
end, "rigs that would flicker rejected")
rejects(function(c)
	c.ai.maxFull = c.ai.maxZombies + 1
end, "more full minds than rigs rejected")
rejects(function(c)
	c.urban.ai.maxFull = c.urban.ai.maxZombies + 1
end, "the same in the city")
rejects(function(c)
	c.urban.ai.unknownSetting = 5
end, "unknown city override rejected")
rejects(function(c)
	c.urban.minSpawnDistance = 0
end, "infected beside the player rejected")
rejects(function(c)
	c.visualQuality.Low = nil
end, "missing visual tier rejected")

print(`config.spec: {passed} checks passed`)
