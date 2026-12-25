--!strict
-- Draws HudModel in the rectangles from Layout. No decisions are made here.

local UserInputService = game:GetService("UserInputService")

local HudModel = require("../Core/HudModel")
local Layout = require("../Core/Layout")

local GRAPHITE = Color3.fromRGB(41, 47, 53)
local NEUTRAL = Color3.fromRGB(218, 221, 216)
local CYAN = Color3.fromRGB(67, 217, 230)
local DANGER = Color3.fromRGB(184, 75, 64)
local AMBER = Color3.fromRGB(230, 183, 99)

export type Callbacks = {
	press: () -> (),
	cycle: () -> (),
	cancel: () -> (),
	fireDown: () -> (),
	fireUp: () -> (),
	reload: () -> (),
	switch: () -> (),
	restart: () -> (),
}

local Hud = {}
Hud.__index = Hud

type Card = {
	frame: Frame,
	title: TextLabel,
	health: TextLabel,
	bar: Frame,
	fill: Frame,
	infection: TextLabel,
	outline: UIStroke,
}
type WeaponCard = {
	frame: Frame,
	name: TextLabel,
	ammo: TextLabel,
	status: TextLabel,
	bar: Frame,
	fill: Frame,
}
type AlertCard = {
	frame: Frame,
	title: TextLabel,
	detail: TextLabel,
	countdown: TextLabel,
	bar: Frame,
	fill: Frame,
}
type ObjectiveCard = {
	frame: Frame,
	title: TextLabel,
	detail: TextLabel,
	clock: TextLabel,
}
type ResultCard = {
	frame: Frame,
	outline: UIStroke,
	title: TextLabel,
	cause: TextLabel,
	rows: { { name: TextLabel, value: TextLabel } },
	status: TextLabel,
	restart: TextButton,
}
type Crosshair = { root: Frame, ticks: { Frame }, marker: TextLabel }
type Fields = {
	gui: ScreenGui,
	_host: Card,
	_target: Card,
	_weapon: WeaponCard,
	_fire: TextButton,
	_reload: TextButton,
	_switch: TextButton,
	_crosshair: Crosshair,
	_notice: TextLabel,
	_possess: TextButton,
	_cycle: TextButton,
	_cancel: TextButton,
	_hint: TextLabel,
	_alert: AlertCard,
	_objective: ObjectiveCard,
	_result: ResultCard,
}
export type Hud = typeof(setmetatable({} :: Fields, Hud))

local function round(object: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

local function label(parent: Instance, bold: boolean): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	text.TextColor3 = NEUTRAL
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Parent = parent
	return text
end

local function panel(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = GRAPHITE
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	round(frame, 6)
	frame.Parent = parent
	return frame
end

local function card(parent: Instance): Card
	local frame = panel(parent)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.new(0, 0, 0)
	bar.BackgroundTransparency = 0.5
	bar.BorderSizePixel = 0
	bar.Parent = frame
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Parent = bar
	-- Shown briefly when the host loses health. No flashing or screen effects.
	local outline = Instance.new("UIStroke")
	outline.Color = DANGER
	outline.Thickness = 2
	outline.Enabled = false
	outline.Parent = frame
	return {
		outline = outline,
		frame = frame,
		title = label(frame, true),
		health = label(frame, false),
		bar = bar,
		fill = fill,
		infection = label(frame, false),
	}
end

local function button(parent: Instance, text: string, onActivated: () -> ()): TextButton
	local control = Instance.new("TextButton")
	control.BackgroundColor3 = GRAPHITE
	control.BackgroundTransparency = 0.2
	control.Font = Enum.Font.GothamBold
	control.TextColor3 = NEUTRAL
	control.Text = text
	control.Selectable = false
	round(control, 10)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = CYAN
	stroke.Thickness = 1.5
	stroke.Parent = control
	control.Activated:Connect(function()
		onActivated()
	end)
	control.Parent = parent
	return control
end

local function weaponCard(parent: Instance): WeaponCard
	local frame = panel(parent)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.new(0, 0, 0)
	bar.BackgroundTransparency = 0.5
	bar.BorderSizePixel = 0
	bar.Parent = frame
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = AMBER
	fill.Parent = bar
	local ammo = label(frame, true)
	ammo.TextXAlignment = Enum.TextXAlignment.Right
	return {
		frame = frame,
		name = label(frame, false),
		ammo = ammo,
		status = label(frame, true),
		bar = bar,
		fill = fill,
	}
end

local function outlined(frame: Frame, color: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 2
	stroke.Parent = frame
	return stroke
end

local function objectiveCard(parent: Instance): ObjectiveCard
	local frame = panel(parent)
	frame.Visible = false
	local clock = label(frame, true)
	clock.TextXAlignment = Enum.TextXAlignment.Right
	return { frame = frame, title = label(frame, true), detail = label(frame, false), clock = clock }
end

-- Danger is carried by a red frame, the "!" and the number. The world stays unfiltered, so
-- cyan candidates keep their contrast.
local function alertCard(parent: Instance): AlertCard
	local frame = panel(parent)
	frame.BackgroundTransparency = 0.1
	frame.Visible = false
	outlined(frame, DANGER)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.new(0, 0, 0)
	bar.BackgroundTransparency = 0.5
	bar.BorderSizePixel = 0
	bar.Parent = frame
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = DANGER
	fill.Parent = bar
	local countdown = label(frame, true)
	countdown.TextXAlignment = Enum.TextXAlignment.Right
	return {
		frame = frame,
		title = label(frame, true),
		detail = label(frame, false),
		countdown = countdown,
		bar = bar,
		fill = fill,
	}
end

local function resultCard(parent: Instance, onRestart: () -> ()): ResultCard
	local frame = panel(parent)
	frame.BackgroundTransparency = 0.08
	frame.Visible = false
	local outline = outlined(frame, DANGER)
	local title = label(frame, true)
	local cause = label(frame, false)
	local status = label(frame, false)
	status.TextColor3 = AMBER
	for _, text in { title, cause, status } do
		text.TextXAlignment = Enum.TextXAlignment.Center
	end
	local rows = {}
	for index = 1, 5 do
		local value = label(frame, true)
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[index] = { name = label(frame, false), value = value }
	end
	local restart = button(parent, "RESTART", onRestart)
	restart.Visible = false
	restart.ZIndex = 2
	restart.Modal = true -- frees a locked mouse while the panel is open
	return {
		frame = frame,
		outline = outline,
		title = title,
		cause = cause,
		rows = rows,
		status = status,
		restart = restart,
	}
end

-- The crosshair follows the aim point, so it ignores insets and covers the whole screen.
local function crosshair(parent: Instance): Crosshair
	local gui = Instance.new("ScreenGui")
	gui.Name = "LastHostCrosshair"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.None
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(0, 0)
	root.Visible = false
	root.Parent = gui
	local ticks = {}
	for index = 1, 4 do
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.BorderSizePixel = 1
		tick.BorderColor3 = Color3.new(0, 0, 0)
		tick.BackgroundColor3 = NEUTRAL
		tick.Size = if index <= 2 then UDim2.fromOffset(2, 7) else UDim2.fromOffset(7, 2)
		tick.Parent = root
		ticks[index] = tick
	end
	local marker = label(root, true)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(120, 24)
	marker.TextXAlignment = Enum.TextXAlignment.Center
	marker.TextStrokeTransparency = 0.3
	marker.Visible = false
	gui.Parent = parent
	return { root = root, ticks = ticks, marker = marker }
end

-- Held buttons must release even if the finger slides off them.
local function holdButton(parent: Instance, text: string, down: () -> (), up: () -> ()): TextButton
	local control = button(parent, text, function() end)
	local held: InputObject? = nil
	control.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			held = input
			down()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == held then
			held = nil
			up()
		end
	end)
	return control
end

function Hud.new(parent: Instance, callbacks: Callbacks): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "LastHostHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local notice = label(gui, true)
	notice.BackgroundColor3 = GRAPHITE
	notice.BackgroundTransparency = 0.2
	notice.TextColor3 = AMBER
	notice.TextXAlignment = Enum.TextXAlignment.Center
	round(notice, 6)
	local hint = label(gui, false)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.TextStrokeTransparency = 0.5

	local self = setmetatable(
		{
			gui = gui,
			_host = card(gui),
			_target = card(gui),
			_weapon = weaponCard(gui),
			_fire = holdButton(gui, "FIRE", callbacks.fireDown, callbacks.fireUp),
			_reload = button(gui, "RELOAD", callbacks.reload),
			_switch = button(gui, "SWAP", callbacks.switch),
			_crosshair = crosshair(parent),
			_notice = notice,
			_possess = button(gui, "POSSESS", callbacks.press),
			_cycle = button(gui, "NEXT", callbacks.cycle),
			_cancel = button(gui, "✕", callbacks.cancel),
			_hint = hint,
			_alert = alertCard(gui),
			_objective = objectiveCard(gui),
			_result = resultCard(gui, callbacks.restart),
		} :: Fields,
		Hud
	)
	gui.Parent = parent
	return self
end

local function place(object: GuiObject, rect: Layout.Rect)
	object.Position = UDim2.fromOffset(rect.x, rect.y)
	object.Size = UDim2.fromOffset(rect.w, rect.h)
end

local function drawCard(target: Card, data: HudModel.Panel?, rect: Layout.Rect, scale: number, extra: string?)
	target.frame.Visible = data ~= nil
	if not data then
		return
	end
	place(target.frame, rect)
	local pad = math.floor(8 * scale)
	local width = rect.w - pad * 2
	local function row(object: GuiObject, y: number, height: number)
		object.Position = UDim2.fromOffset(pad, math.floor(y * scale))
		object.Size = UDim2.fromOffset(width, math.floor(height * scale))
	end
	row(target.title, 4, 20)
	row(target.health, 26, 16)
	row(target.bar, 46, 8)
	row(target.infection, 58, 16)
	target.title.Text = data.title
	target.title.TextSize = math.floor(18 * scale)
	target.health.Text = if data.critical then `{data.health}   ! CRITICAL` else data.health
	target.health.TextSize = math.floor(14 * scale)
	target.fill.Size = UDim2.fromScale(data.healthRatio, 1)
	target.fill.BackgroundColor3 = if data.critical then DANGER else NEUTRAL
	target.infection.Text = if extra then `{data.infection}  ·  {extra}` else data.infection
	target.infection.TextSize = math.floor(14 * scale)
end

local function drawWeapon(target: WeaponCard, data: HudModel.Weapon?, rect: Layout.Rect, scale: number)
	target.frame.Visible = data ~= nil
	if not data then
		return
	end
	place(target.frame, rect)
	local function s(value: number): number
		return math.floor(value * scale)
	end
	local pad = s(8)
	target.name.Position = UDim2.fromOffset(pad, s(4))
	target.name.Size = UDim2.fromOffset(rect.w - pad * 2, s(18))
	target.name.TextSize = s(15)
	target.name.Text = data.name
	target.ammo.Position = UDim2.fromOffset(pad, s(22))
	target.ammo.Size = UDim2.fromOffset(rect.w - pad * 2, s(22))
	target.ammo.TextSize = s(20)
	target.ammo.TextColor3 = if data.low then DANGER else NEUTRAL
	target.ammo.Text = data.ammo
	target.status.Position = UDim2.fromOffset(pad, s(24))
	target.status.Size = UDim2.fromOffset(math.floor(rect.w * 0.6), s(18))
	target.status.TextSize = s(13)
	target.status.TextColor3 = AMBER
	target.status.Text = data.status
	target.bar.Visible = data.reloadFraction > 0
	target.bar.Position = UDim2.fromOffset(pad, s(48))
	target.bar.Size = UDim2.fromOffset(rect.w - pad * 2, s(4))
	target.fill.Size = UDim2.fromScale(data.reloadFraction, 1)
end

local function drawAlert(target: AlertCard, data: HudModel.Emergency?, rect: Layout.Rect, scale: number)
	target.frame.Visible = data ~= nil
	if not data then
		return
	end
	place(target.frame, rect)
	local function s(value: number): number
		return math.floor(value * scale)
	end
	local pad = s(10)
	local width = rect.w - pad * 2
	local textW = math.floor(width * 0.65)
	target.title.Position = UDim2.fromOffset(pad, s(6))
	target.title.Size = UDim2.fromOffset(textW, s(22))
	target.title.TextSize = s(18)
	target.title.Text = data.title
	target.detail.Position = UDim2.fromOffset(pad, s(28))
	target.detail.Size = UDim2.fromOffset(textW, s(18))
	target.detail.TextSize = s(14)
	target.detail.Text = data.detail
	target.countdown.Position = UDim2.fromOffset(pad + textW, s(6))
	target.countdown.Size = UDim2.fromOffset(width - textW, s(40))
	target.countdown.TextSize = s(36)
	target.countdown.Text = data.countdown
	target.bar.Position = UDim2.fromOffset(pad, s(51))
	target.bar.Size = UDim2.fromOffset(width, math.max(3, s(6)))
	target.fill.Size = UDim2.fromScale(data.fraction, 1)
end

local function drawObjective(
	target: ObjectiveCard,
	data: HudModel.Objective?,
	rect: Layout.Rect,
	scale: number
)
	target.frame.Visible = data ~= nil
	if not data then
		return
	end
	place(target.frame, rect)
	local function s(value: number): number
		return math.floor(value * scale)
	end
	local pad = s(10)
	local width = rect.w - pad * 2
	local textW = math.floor(width * 0.7)
	target.title.Position = UDim2.fromOffset(pad, s(5))
	target.title.Size = UDim2.fromOffset(textW, s(18))
	target.title.TextSize = s(14)
	target.title.Text = data.title
	target.detail.Position = UDim2.fromOffset(pad, s(23))
	target.detail.Size = UDim2.fromOffset(textW, s(16))
	target.detail.TextSize = s(13)
	target.detail.Text = data.detail
	target.clock.Position = UDim2.fromOffset(pad + textW, s(6))
	target.clock.Size = UDim2.fromOffset(width - textW, s(32))
	target.clock.TextSize = s(24)
	target.clock.Text = data.clock
	target.clock.TextColor3 = if data.urgent then AMBER else NEUTRAL
end

local function drawResult(target: ResultCard, data: HudModel.ResultPanel?, layout: Layout.Layout)
	target.frame.Visible = data ~= nil
	target.restart.Visible = data ~= nil
	if not data then
		return
	end
	local rect, scale = layout.result, layout.scale
	place(target.frame, rect)
	-- The title says it as well, so the color is not the only difference.
	target.outline.Color = if data.won then CYAN else DANGER
	local pad = math.floor(20 * scale)
	local width = rect.w - pad * 2
	local function row(object: TextLabel, y: number, height: number, size: number, text: string)
		object.Position = UDim2.fromOffset(pad, math.floor(y * scale))
		object.Size = UDim2.fromOffset(width, math.floor(height * scale))
		object.TextSize = math.floor(size * scale)
		object.Text = text
	end
	row(target.title, 14, 32, 26, data.title)
	row(target.cause, 48, 20, 15, data.cause)
	for index, entry in target.rows do
		local stat = data.stats[index]
		local y = 80 + (index - 1) * 26
		row(entry.name, y, 22, 16, if stat then stat.label else "")
		row(entry.value, y, 22, 18, if stat then stat.value else "")
	end
	row(target.status, 216, 20, 14, data.status)
	place(target.restart, layout.restart)
	target.restart.Text = data.button
	target.restart.TextSize = math.floor(18 * scale)
	target.restart.Active = not data.busy
	target.restart.AutoButtonColor = not data.busy
	target.restart.TextTransparency = if data.busy then 0.45 else 0
end

local function drawCrosshair(target: Crosshair, model: HudModel.Model, viewportHeight: number)
	-- Gap matches the weapon's spread at the current field of view.
	local camera = workspace.CurrentCamera
	local halfView = math.tan(math.rad(if camera then camera.FieldOfView else 70) / 2)
	local gap = math.max(6, math.tan(math.rad(model.spreadDegrees)) / halfView * viewportHeight / 2)
	local offsets = { Vector2.new(0, -gap), Vector2.new(0, gap), Vector2.new(-gap, 0), Vector2.new(gap, 0) }
	for index, tick in target.ticks do
		tick.Position = UDim2.fromOffset(offsets[index].X, offsets[index].Y)
	end
	-- Shape and text differ for a hit and a kill, not only color.
	target.marker.Visible = model.marker ~= nil
	target.marker.Text = if model.marker == "kill" then "✕ DOWN" else "✕"
	target.marker.TextColor3 = if model.marker == "kill" then AMBER else NEUTRAL
	target.marker.TextSize = 20
end

-- Call every frame with the aim point in viewport pixels, or nil to hide the crosshair.
function Hud.setAim(self: Hud, point: Vector2?)
	self._crosshair.root.Visible = point ~= nil
	if point then
		self._crosshair.root.Position = UDim2.fromOffset(point.X, point.Y)
	end
end

function Hud.render(self: Hud, model: HudModel.Model, layout: Layout.Layout, isTouch: boolean)
	local scale = layout.scale
	drawCard(self._host, model.host, layout.host, scale, nil)
	self._host.outline.Enabled = model.hurt
	drawCard(
		self._target,
		model.target,
		layout.target,
		scale,
		if model.target then model.target.equipment else nil
	)
	drawWeapon(self._weapon, model.weapon, layout.equipment, scale)
	drawCrosshair(self._crosshair, model, self.gui.AbsoluteSize.Y)
	drawAlert(self._alert, model.emergency, layout.emergency, scale)
	drawObjective(self._objective, model.objective, layout.objective, scale)
	drawResult(self._result, model.result, layout)
	self._possess.Visible = model.result == nil

	local armed = isTouch and model.weapon ~= nil
	local combatButtons: { { any } } = {
		{ self._fire, layout.fire, armed },
		{ self._reload, layout.reload, armed },
		{ self._switch, layout.switch, armed and model.weapon ~= nil and model.weapon.canSwitch },
	}
	for _, pair in combatButtons do
		local control = pair[1] :: TextButton
		control.Visible = pair[3] :: boolean
		control.TextSize = math.floor(14 * scale)
		place(control, pair[2] :: Layout.Rect)
	end

	self._notice.Visible = model.notice ~= nil
	place(self._notice, layout.notice)
	self._notice.TextSize = math.floor(14 * scale)
	self._notice.TextWrapped = true
	self._notice.Text = model.notice or ""

	place(self._possess, layout.possess)
	self._possess.Text = if isTouch then model.possess.label else `{model.possess.label}\n[Q]`
	self._possess.TextSize = math.floor(14 * scale)
	local enabled = model.possess.state == "ready" or model.possess.state == "selecting"
	self._possess.TextTransparency = if enabled then 0 else 0.45
	self._possess.BackgroundTransparency = if model.possess.state == "selecting" then 0 else 0.25

	for _, pair in { { self._cycle, layout.cycle }, { self._cancel, layout.cancel } } :: { { any } } do
		local control = pair[1] :: TextButton
		control.Visible = model.targeting
		control.TextSize = math.floor(14 * scale)
		place(control, pair[2] :: Layout.Rect)
	end

	self._cancel.Text = model.cancelLabel

	self._hint.Visible = model.hint ~= ""
	self._hint.Text = model.hint
	self._hint.TextSize = math.floor(13 * scale)
	self._hint.Position =
		UDim2.fromOffset(layout.possess.x + layout.possess.w / 2 - 160, layout.possess.y - 20)
	self._hint.Size = UDim2.fromOffset(320, 18)
end

return Hud
