--!strict
-- Plays Roblox's default R15 movement clips on the controlled rig. Server-created rigs do
-- not receive the default Animate script.

local ContentProvider = game:GetService("ContentProvider")

local AssetBudget = require("../Core/AssetBudget")
local Locomotion = require("../Core/Locomotion")

local FADE = 0.2
local MAX_ATTEMPTS = 3
local BACKOFF = 1

local Movement = {}
Movement.__index = Movement

type Fields = {
	_ids: { [string]: string },
	_model: Model?,
	_tracks: { [string]: AnimationTrack },
	_current: string?,
	_budget: AssetBudget.AssetBudget,
}
export type Movement = typeof(setmetatable({} :: Fields, Movement))

export type Ids = { idle: string, walk: string, run: string, jump: string, fall: string }

-- Asks once whether each clip can be downloaded, so a missing permission is reported.
local function preload(self: Movement)
	local animations: { Instance } = {}
	local clipOf: { [string]: string } = {}
	for clip, id in self._ids do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		clipOf[id] = clip
		table.insert(animations, animation)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(animations, function(contentId, status)
				local clip = clipOf[contentId]
				if clip and status == Enum.AssetFetchStatus.Failure then
					self._budget:disable(clip, "download failed")
				end
			end)
		end)
	end)
end

function Movement.new(ids: Ids): Movement
	local self = setmetatable({
		_ids = ids :: any,
		_model = nil,
		_tracks = {},
		_current = nil,
		_budget = AssetBudget.new(MAX_ATTEMPTS, BACKOFF, function(clip, reason)
			warn(`[LastHost] animation "{clip}" unavailable: {reason}`)
		end),
	} :: Fields, Movement)
	preload(self)
	return self
end

local function stopAll(self: Movement)
	for _, track in self._tracks do
		track:Stop(FADE)
		track:Destroy()
	end
	self._tracks = {}
	self._current = nil
end

local function trackFor(self: Movement, animator: Animator, clip: string): AnimationTrack?
	local existing = self._tracks[clip]
	if existing then
		return existing
	end
	if not self._budget:canTry(clip, os.clock()) then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = self._ids[clip]
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		self._budget:failed(clip, os.clock(), tostring(track))
		return nil
	end
	self._budget:succeeded(clip)
	local loaded = track :: AnimationTrack
	loaded.Priority = Enum.AnimationPriority.Core
	loaded.Looped = clip ~= "jump"
	self._tracks[clip] = loaded
	return loaded
end

-- Pass nil to stop. Safe to call every tick.
function Movement.update(self: Movement, model: Model?)
	if model ~= self._model then
		stopAll(self)
		self._model = model
	end
	if not model then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
		stopAll(self)
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local choice =
		Locomotion.choose(Vector3.new(velocity.X, 0, velocity.Z).Magnitude, humanoid:GetState().Name)
	local track = trackFor(self, animator, choice.clip)
	if not track then
		return
	end
	if self._current ~= choice.clip then
		local previous = if self._current then self._tracks[self._current] else nil
		if previous then
			previous:Stop(FADE)
		end
		track:Play(FADE)
		self._current = choice.clip
	end
	track:AdjustSpeed(choice.rate)
end

return Movement
