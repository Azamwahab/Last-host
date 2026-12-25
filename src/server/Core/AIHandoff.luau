--!strict
--[[
	Contract between body ownership and AI. A body's AI may act only through a lease.
	A lease dies as soon as the body changes controller, so a delayed AI callback
	(pathfinding, timers) cannot move a body that a player now controls.

	NPC behavior (P2) supplies a Driver and wraps every asynchronous step in run().
]]

local HostRegistry = require("./HostRegistry")

export type Lease = { read bodyId: string, read generation: number }

export type Driver = {
	start: (body: HostRegistry.Body, lease: Lease) -> (),
	stop: (body: HostRegistry.Body) -> (),
}

local AIHandoff = {}
AIHandoff.__index = AIHandoff

type Fields = {
	_registry: HostRegistry.HostRegistry,
	_driver: Driver,
	_log: (string) -> (),
	_active: { [string]: Lease },
}
export type AIHandoff = typeof(setmetatable({} :: Fields, AIHandoff))

function AIHandoff.new(registry: HostRegistry.HostRegistry, driver: Driver, log: (string) -> ()): AIHandoff
	return setmetatable(
		{
			_registry = registry,
			_driver = driver,
			_log = log,
			_active = {},
		} :: Fields,
		AIHandoff
	)
end

function AIHandoff.isCurrent(self: AIHandoff, lease: Lease): boolean
	local body = self._registry:get(lease.bodyId)
	return body ~= nil
		and self._active[lease.bodyId] == lease
		and body.controller.kind == "AI"
		and body.generation == lease.generation
end

-- Starts AI once for a body that the registry already assigns to AI.
function AIHandoff.grant(self: AIHandoff, bodyId: string): Lease?
	local body = self._registry:get(bodyId)
	if not body or body.controller.kind ~= "AI" then
		return nil
	end
	local existing = self._active[bodyId]
	if existing and self:isCurrent(existing) then
		return existing
	end
	local lease: Lease = table.freeze({ bodyId = bodyId, generation = body.generation })
	self._active[bodyId] = lease
	local ok, err = pcall(self._driver.start, body, lease)
	if not ok then
		self._log(`AI start failed for {bodyId}: {err}`)
	end
	return lease
end

function AIHandoff.revoke(self: AIHandoff, bodyId: string)
	if not self._active[bodyId] then
		return
	end
	self._active[bodyId] = nil
	local body = self._registry:get(bodyId)
	if body then
		local ok, err = pcall(self._driver.stop, body)
		if not ok then
			self._log(`AI stop failed for {bodyId}: {err}`)
		end
	end
end

-- Runs an AI step only while the lease is current. Returns whether it ran.
function AIHandoff.run(self: AIHandoff, lease: Lease, step: (body: HostRegistry.Body) -> ()): boolean
	local body = self._registry:get(lease.bodyId)
	if not body or not self:isCurrent(lease) then
		return false
	end
	step(body)
	return true
end

return AIHandoff
