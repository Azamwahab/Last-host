--!strict
--[[
	The one pathway for health changes. The registry value is authoritative; the engine
	rig only mirrors it. Pure logic.
]]

local HostRegistry = require("./HostRegistry")

export type Dependencies = {
	registry: HostRegistry.HostRegistry,
	show: (body: HostRegistry.Body, health: number) -> (), -- mirror onto the rig
	died: (bodyId: string) -> (),
}

local Vitals = {}
Vitals.__index = Vitals

type Fields = { _deps: Dependencies }
export type Vitals = typeof(setmetatable({} :: Fields, Vitals))

-- Rig health is stored at lower precision, so tiny differences are not real changes.
local EPSILON = 0.01

function Vitals.new(deps: Dependencies): Vitals
	return setmetatable({ _deps = deps } :: Fields, Vitals)
end

-- Returns the health actually removed and whether the body died from it.
function Vitals.damage(self: Vitals, bodyId: string, amount: number): (number, boolean)
	local body = self._deps.registry:get(bodyId)
	if not body or body.state.health <= 0 or not (amount > 0 and amount < math.huge) then
		return 0, false
	end
	local before = body.state.health
	local after = math.max(0, before - amount)
	if after < EPSILON then
		after = 0
	end
	self._deps.registry:setHealth(bodyId, after)
	self._deps.show(body, after)
	if after == 0 then
		self._deps.died(bodyId)
	end
	return before - after, after == 0
end

-- The rig reported a health value. Losses from the world (falls, reset) enter the same
-- pathway; anything that raises health is overwritten with the authoritative value.
function Vitals.observe(self: Vitals, bodyId: string, observed: number)
	local body = self._deps.registry:get(bodyId)
	if not body or observed ~= observed then
		return
	end
	local health = body.state.health
	if observed < health - EPSILON then
		self:damage(bodyId, health - observed)
	elseif observed > health + EPSILON then
		self._deps.show(body, health)
	end
end

return Vitals
