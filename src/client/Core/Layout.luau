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
	-- Touch only; empty on desktop.
	fire: Rect,
	reload: Rect,
	switch: Rect,
	emergency: Rect, -- replaces the top of the target column while a rescue runs
	failure: Rect,
	restart: Rect, -- inside failure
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

-- With emergency set, no host or weapon is shown, so the top centre is free.
function Layout.compute(width: number, height: number, touch: boolean, emergency: boolean?): Layout
	local scale = math.clamp(math.min(width / 1280, height / 720), 0.75, 1.25)
	local function s(value: number): number
		return math.floor(value * scale + 0.5)
	end
	local margin = s(16)

	local panelW, hostH, equipH = s(240), s(84), s(56)
	local targetW, targetH = s(260), s(84)
	local button = math.max(MIN_TOUCH, s(76))
	local small = math.max(MIN_TOUCH, s(60))

	local fireSize = math.max(56, s(92))

	local host: Rect, equipment: Rect, possess: Rect, cycle: Rect, cancel: Rect
	local none = { x = 0, y = 0, w = 0, h = 0 }
	local fire: Rect, reload: Rect, switch: Rect = none, none, none
	if touch then
		host = { x = margin, y = margin, w = panelW, h = hostH }
		equipment = { x = margin, y = margin + hostH + s(8), w = panelW, h = equipH }
		local reserved = Layout.reserved(width, height)[2]
		fire = { x = width - margin - fireSize, y = reserved.y - s(8) - fireSize, w = fireSize, h = fireSize }
		reload = { x = fire.x - s(10) - small, y = fire.y + (fireSize - small), w = small, h = small }
		switch = { x = reload.x - s(10) - small, y = reload.y, w = small, h = small }
		possess = { x = width - margin - button, y = fire.y - s(8) - button, w = button, h = button }
		cycle = { x = possess.x - s(10) - small, y = possess.y + (button - small), w = small, h = small }
		cancel = { x = cycle.x - s(10) - small, y = cycle.y, w = small, h = small }
	else
		host = { x = margin, y = height - margin - hostH, w = panelW, h = hostH }
		equipment = { x = width - margin - panelW, y = height - margin - equipH, w = panelW, h = equipH }
		possess = { x = (width - button) / 2, y = height - margin - button, w = button, h = button }
		cycle = { x = possess.x + button + s(10), y = possess.y + (button - small), w = small, h = small }
		cancel = { x = possess.x - s(10) - small, y = cycle.y, w = small, h = small }
	end

	local alertW, alertH = s(300), s(64)
	local alert = { x = (width - alertW) / 2, y = margin, w = alertW, h = alertH }
	local target = { x = (width - targetW) / 2, y = margin, w = targetW, h = targetH }
	if emergency then
		target.y = alert.y + alertH + s(6)
	elseif touch and target.x < host.x + host.w + s(8) then
		target.x = width - margin - targetW
	end
	local noticeW, noticeH = s(280), s(32)
	local notice = { x = (width - noticeW) / 2, y = target.y + targetH + s(8), w = noticeW, h = noticeH }
	if not emergency and touch and notice.x < host.x + host.w + s(8) then
		notice.x = width - margin - noticeW
	end

	local restartH = math.max(MIN_TOUCH, s(52))
	local failureW, failureH = s(380), s(212) + restartH
	local failure = { x = (width - failureW) / 2, y = (height - failureH) / 2, w = failureW, h = failureH }
	local restartW = s(220)
	local restart = {
		x = (width - restartW) / 2,
		y = failure.y + failureH - s(16) - restartH,
		w = restartW,
		h = restartH,
	}

	return {
		scale = scale,
		host = host,
		equipment = equipment,
		target = target,
		notice = notice,
		possess = possess,
		cycle = cycle,
		cancel = cancel,
		fire = fire,
		reload = reload,
		switch = switch,
		emergency = alert,
		failure = failure,
		restart = restart,
	}
end

return Layout
