--!strict
-- Draws HudModel in the rectangles from Layout. No decisions are made here.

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
}
type Fields = {
	gui: ScreenGui,
	_host: Card,
	_target: Card,
	_equipment: TextLabel,
	_notice: TextLabel,
	_possess: TextButton,
	_cycle: TextButton,
	_cancel: TextButton,
	_hint: TextLabel,
	_reticle: TextLabel,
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
	return {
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

function Hud.new(parent: Instance, callbacks: Callbacks): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "LastHostHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local equipment = label(panel(gui), false)
	local notice = label(gui, true)
	notice.BackgroundColor3 = GRAPHITE
	notice.BackgroundTransparency = 0.2
	notice.TextColor3 = AMBER
	notice.TextXAlignment = Enum.TextXAlignment.Center
	round(notice, 6)
	local hint = label(gui, false)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.TextStrokeTransparency = 0.5

	-- Marks the aim point used to rank targets. It ignores insets so that it sits at the
	-- true centre of the camera view.
	local aim = Instance.new("ScreenGui")
	aim.Name = "LastHostReticle"
	aim.ResetOnSpawn = false
	aim.ScreenInsets = Enum.ScreenInsets.None
	local reticle = label(aim, false)
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Position = UDim2.fromScale(0.5, 0.5)
	reticle.Size = UDim2.fromOffset(20, 20)
	reticle.TextSize = 20
	reticle.TextXAlignment = Enum.TextXAlignment.Center
	reticle.TextStrokeTransparency = 0.5
	reticle.Text = "+"
	reticle.Visible = false
	aim.Parent = parent

	local self = setmetatable({
		gui = gui,
		_reticle = reticle,
		_host = card(gui),
		_target = card(gui),
		_equipment = equipment,
		_notice = notice,
		_possess = button(gui, "POSSESS", callbacks.press),
		_cycle = button(gui, "NEXT", callbacks.cycle),
		_cancel = button(gui, "✕", callbacks.cancel),
		_hint = hint,
	} :: Fields, Hud)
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

function Hud.render(self: Hud, model: HudModel.Model, layout: Layout.Layout, isTouch: boolean)
	local scale = layout.scale
	drawCard(self._host, model.host, layout.host, scale, nil)
	drawCard(
		self._target,
		model.target,
		layout.target,
		scale,
		if model.target then model.target.equipment else nil
	)

	local equipmentPanel = self._equipment.Parent :: Frame
	equipmentPanel.Visible = model.host ~= nil
	place(equipmentPanel, layout.equipment)
	self._equipment.Position = UDim2.fromOffset(math.floor(8 * scale), 0)
	self._equipment.Size = UDim2.new(1, -math.floor(16 * scale), 1, 0)
	self._equipment.TextSize = math.floor(15 * scale)
	self._equipment.Text = if model.host then model.host.equipment else ""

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

	self._reticle.Visible = model.targeting

	self._hint.Visible = model.hint ~= ""
	self._hint.Text = model.hint
	self._hint.TextSize = math.floor(13 * scale)
	self._hint.Position = UDim2.fromOffset(layout.possess.x + layout.possess.w / 2 - 160, layout.possess.y - 20)
	self._hint.Size = UDim2.fromOffset(320, 18)
end

return Hud
