--!strict
--[[
	Where the server believes a player's host is. Pure logic.

	A client owns the physics of its host, so the position the server sees is only a claim.
	The guard accepts a claim that a host could have reached on foot since the last one it
	accepted. Otherwise it keeps the last valid position until enough time has passed for
	the claim to be possible, so an honest player recovers from a lag spike by itself.

	It never moves anybody. It only decides which position possession and rescues may be
	judged from. It does not notice walking through walls, slow cheating or false aim, so
	it does not replace the movement validation that public testing requires.
]]

export type Vec = { x: number, y: number, z: number }

export type Settings = {
	speed: number, -- studs per second along the ground, with some tolerance
	rise: number, -- studs per second upward; falling is not limited
	slack: number, -- studs that are always allowed, for jumps and jitter
	reserve: number, -- seconds of unused movement kept for a late burst of updates
}

type Track = { valid: Vec, at: number, ground: number, height: number, verified: boolean }

local MovementGuard = {}
MovementGuard.__index = MovementGuard

type Fields = { _settings: Settings, _tracks: { [string]: Track } }
export type MovementGuard = typeof(setmetatable({} :: Fields, MovementGuard))

function MovementGuard.new(settings: Settings): MovementGuard
	return setmetatable({ _settings = settings, _tracks = {} } :: Fields, MovementGuard)
end

-- The server itself moved or owned the body until now, so its position is trusted.
function MovementGuard.trust(self: MovementGuard, bodyId: string, position: Vec, now: number)
	local settings = self._settings
	self._tracks[bodyId] = {
		valid = position,
		at = now,
		ground = settings.slack,
		height = settings.slack,
		verified = true,
	}
end

-- Takes one claim. Returns whether it is believed.
function MovementGuard.observe(self: MovementGuard, bodyId: string, position: Vec, now: number): boolean
	local track, settings = self._tracks[bodyId], self._settings
	if not track then
		self:trust(bodyId, position, now)
		return true
	end
	local passed = math.max(0, now - track.at)
	track.at = now
	track.ground += settings.speed * passed
	track.height += settings.rise * passed
	local dx, dz = position.x - track.valid.x, position.z - track.valid.z
	local moved, rose = math.sqrt(dx * dx + dz * dz), math.max(0, position.y - track.valid.y)
	-- Written so that NaN is refused.
	track.verified = moved <= track.ground and rose <= track.height and position.y == position.y
	if track.verified then
		track.valid = position
		track.ground = math.min(track.ground - moved, settings.slack + settings.speed * settings.reserve)
		track.height = math.min(track.height - rose, settings.slack + settings.rise * settings.reserve)
	end
	return track.verified
end

function MovementGuard.isVerified(self: MovementGuard, bodyId: string): boolean
	local track = self._tracks[bodyId]
	return track == nil or track.verified
end

-- The last position that was believed, or nil for a body that is not watched.
function MovementGuard.lastValid(self: MovementGuard, bodyId: string): Vec?
	local track = self._tracks[bodyId]
	return if track then track.valid else nil
end

function MovementGuard.forget(self: MovementGuard, bodyId: string)
	self._tracks[bodyId] = nil
end

return MovementGuard
