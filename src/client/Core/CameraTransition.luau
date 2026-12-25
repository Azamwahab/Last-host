--!strict
--[[
	State of the camera during a transfer. Pure logic: the view applies the result.

	idle -> holding (request sent) -> blending (new body confirmed) -> idle
	Any failure, timeout or missing rig returns to idle so the camera cannot stay stuck.
]]

export type Settings = {
	transitionDuration: number,
	transitionWait: number,
	maxCameraHold: number,
}

export type Step = { action: "none" | "hold" | "blend" | "finish" | "abort", alpha: number }

local CameraTransition = {}
CameraTransition.__index = CameraTransition

type Fields = {
	mode: "idle" | "holding" | "blending",
	targetId: string?,
	_settings: Settings,
	_since: number,
	_blendStart: number?,
	_duration: number,
}
export type CameraTransition = typeof(setmetatable({} :: Fields, CameraTransition))

function CameraTransition.new(settings: Settings): CameraTransition
	return setmetatable(
		{
			mode = "idle" :: "idle",
			targetId = nil,
			_settings = settings,
			_since = 0,
			_blendStart = nil,
			_duration = 0,
		} :: Fields,
		CameraTransition
	)
end

function CameraTransition.hold(self: CameraTransition, now: number)
	self.mode = "holding"
	self.targetId = nil
	self._since = now
	self._blendStart = nil
end

-- instant skips the movement (first body, or the player asked for reduced motion).
function CameraTransition.blendTo(self: CameraTransition, targetId: string, now: number, instant: boolean)
	self.mode = "blending"
	self.targetId = targetId
	self._since = now
	self._blendStart = nil
	self._duration = if instant then 0 else self._settings.transitionDuration
end

function CameraTransition.cancel(self: CameraTransition)
	self.mode = "idle"
	self.targetId = nil
	self._blendStart = nil
end

-- blocked: the straight path to the new view passes through solid geometry.
function CameraTransition.update(
	self: CameraTransition,
	now: number,
	targetReady: boolean,
	blocked: boolean?
): Step
	if self.mode == "idle" then
		return { action = "none", alpha = 0 }
	end
	if self.mode == "holding" then
		if now - self._since > self._settings.maxCameraHold then
			self:cancel()
			return { action = "abort", alpha = 0 }
		end
		return { action = "hold", alpha = 0 }
	end

	if not targetReady then
		-- Before the blend starts, wait for replication; losing the rig mid-blend aborts.
		if self._blendStart or now - self._since > self._settings.transitionWait then
			self:cancel()
			return { action = "abort", alpha = 0 }
		end
		return { action = "hold", alpha = 0 }
	end
	local started: number = self._blendStart or now
	self._blendStart = started
	local progress = if self._duration <= 0 or blocked
		then 1 -- cut rather than glide through a wall
		else math.min(1, (now - started) / self._duration)
	if progress >= 1 then
		self:cancel()
		return { action = "finish", alpha = 1 }
	end
	return { action = "blend", alpha = progress * progress * (3 - 2 * progress) }
end

return CameraTransition
