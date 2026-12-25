--!strict
--[[
	HUD rectangles in pixels inside the safe area. Pure logic, so overlap can be tested.

	Touch layouts keep clear of the default joystick (lower left) and jump button (lower
	right). Those zones are estimates and need checking on a device.
]]

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	scale: number,
	host: Rect,
	equipment: Rect,
	target: Rect,
	notice: Rect,
	possess: Rect,
	cycle: Rect,
	cancel: Rect,
}

local Layout = {}

local MIN_TOUCH = 48

function Layout.reserved(width: number, height: number): { Rect }
	local jump = if math.min(width, height) <= 500 then { w = 105, h = 105 } else { w = 180, h = 220 }
	return {
		{ x = 0, y = height * 0.5, w = width * 0.32, h = height * 0.5 }, -- joystick
		{ x = width - jump.w, y = height - jump.h, w = jump.w, h = jump.h }, -- jump
	}
end

function Layout.compute(width: number, height: number, touch: boolean): Layout
	local scale = math.clamp(math.min(width / 1280, height / 720), 0.75, 1.25)
	local function s(value: number): number
		return math.floor(value * scale + 0.5)
	end
	local margin = s(16)

	local panelW, hostH, equipH = s(240), s(84), s(40)
	local targetW, targetH = s(260), s(84)
	local button = math.max(MIN_TOUCH, s(76))
	local small = math.max(MIN_TOUCH, s(60))

	local host: Rect, equipment: Rect, possess: Rect, cycle: Rect, cancel: Rect
	if touch then
		host = { x = margin, y = margin, w = panelW, h = hostH }
		equipment = { x = margin, y = margin + hostH + s(8), w = panelW, h = equipH }
		local reserved = Layout.reserved(width, height)[2]
		possess = { x = width - margin - button, y = reserved.y - s(8) - button, w = button, h = button }
		cycle = { x = possess.x - s(10) - small, y = possess.y + (button - small), w = small, h = small }
		cancel = { x = cycle.x - s(10) - small, y = cycle.y, w = small, h = small }
	else
		host = { x = margin, y = height - margin - hostH, w = panelW, h = hostH }
		equipment = { x = width - margin - panelW, y = height - margin - equipH, w = panelW, h = equipH }
		possess = { x = (width - button) / 2, y = height - margin - button, w = button, h = button }
		cycle = { x = possess.x + button + s(10), y = possess.y + (button - small), w = small, h = small }
		cancel = { x = possess.x - s(10) - small, y = cycle.y, w = small, h = small }
	end

	local target = { x = (width - targetW) / 2, y = margin, w = targetW, h = targetH }
	if touch and target.x < host.x + host.w + s(8) then
		target.x = width - margin - targetW
	end
	local noticeW, noticeH = s(280), s(32)
	local notice = { x = (width - noticeW) / 2, y = target.y + targetH + s(8), w = noticeW, h = noticeH }
	if touch and notice.x < host.x + host.w + s(8) then
		notice.x = width - margin - noticeW
	end

	return {
		scale = scale,
		host = host,
		equipment = equipment,
		target = target,
		notice = notice,
		possess = possess,
		cycle = cycle,
		cancel = cancel,
	}
end

return Layout
