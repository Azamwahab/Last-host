--!strict
-- Camera kick that always returns to where it started. Pure logic.

local RISE_PER_SECOND = 40 -- degrees
local RECOVERY_RATE = 9
local MAX_HELD = 8

local Recoil = {}
Recoil.__index = Recoil

type Fields = { _pending: number, _held: number }
export type Recoil = typeof(setmetatable({} :: Fields, Recoil))

function Recoil.new(): Recoil
	return setmetatable({ _pending = 0, _held = 0 } :: Fields, Recoil)
end

function Recoil.kick(self: Recoil, degrees: number)
	self._pending = math.min(MAX_HELD, self._pending + degrees)
end

-- Degrees of pitch to add this frame. All returned values eventually sum to zero.
function Recoil.step(self: Recoil, dt: number): number
	local up = math.min(self._pending, RISE_PER_SECOND * dt)
	self._pending -= up
	local down = self._held * math.min(1, RECOVERY_RATE * dt)
	if self._pending == 0 and up == 0 and self._held < 0.01 then
		down = self._held
	end
	self._held += up - down
	return up - down
end

return Recoil
