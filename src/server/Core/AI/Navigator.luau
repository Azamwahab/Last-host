--!strict
--[[
	Movement for one agent: walk straight when the way is clear, otherwise follow a path.
	Pure logic. Every new or cancelled route raises the token, so a path computed for an
	earlier route is ignored when it arrives.
]]

local Vec = require("./Vec")

export type Waypoint = { x: number, y: number, z: number, jump: boolean? }

export type Settings = {
	arriveRadius: number,
	waypointRadius: number,
	replanInterval: number,
	replanDistance: number,
	clearInterval: number,
	stuckSeconds: number,
	stuckDistance: number,
	maxStuck: number,
	maxPathFailures: number,
}

export type Environment = {
	clear: (goal: Vec.Vec) -> boolean,
	move: (point: Vec.Vec, final: boolean) -> (),
	jump: () -> (),
	requestPath: (goal: Vec.Vec, token: number) -> boolean,
}

export type Nav = {
	goal: Vec.Vec?,
	token: number,
	waypoints: { Waypoint }?,
	index: number,
	pathGoal: Vec.Vec?,
	pending: boolean,
	nextRequestAt: number,
	clearCheckedAt: number,
	clearResult: boolean,
	progressAt: number,
	progressPosition: Vec.Vec?,
	stuck: number,
	failures: number,
}

export type Status = "idle" | "arrived" | "moving" | "waiting" | "unreachable"

local Navigator = {}

function Navigator.new(): Nav
	return {
		goal = nil,
		token = 0,
		waypoints = nil,
		index = 1,
		pathGoal = nil,
		pending = false,
		nextRequestAt = 0,
		clearCheckedAt = -math.huge,
		clearResult = false,
		progressAt = 0,
		progressPosition = nil,
		stuck = 0,
		failures = 0,
	}
end

function Navigator.cancel(nav: Nav)
	nav.goal = nil
	nav.token += 1
	nav.waypoints = nil
	nav.pathGoal = nil
	nav.pending = false
	nav.clearCheckedAt = -math.huge
	nav.progressPosition = nil
	nav.stuck = 0
	nav.failures = 0
end

-- A moving target may be updated often; the route is kept until it has moved far enough.
function Navigator.setGoal(nav: Nav, settings: Settings, goal: Vec.Vec)
	local previous = nav.goal
	if previous and Vec.flat(previous, goal) > settings.replanDistance then
		nav.clearCheckedAt = -math.huge
		nav.failures = 0
	end
	nav.goal = goal
end

function Navigator.deliver(nav: Nav, settings: Settings, token: number, waypoints: { Waypoint }?): boolean
	if token ~= nav.token or not nav.pending then
		return false
	end
	nav.pending = false
	if not waypoints or #waypoints == 0 then
		nav.failures += 1
		nav.waypoints = nil
	else
		nav.failures = 0
		nav.waypoints = waypoints
		nav.index = if #waypoints > 1 then 2 else 1 -- the first is where we stand
	end
	return true
end

function Navigator.step(
	nav: Nav,
	settings: Settings,
	position: Vec.Vec,
	now: number,
	env: Environment
): Status
	local goal = nav.goal
	if not goal then
		return "idle"
	end
	if Vec.flat(position, goal) <= settings.arriveRadius then
		nav.progressPosition = nil
		nav.stuck = 0
		return "arrived"
	end
	if nav.failures >= settings.maxPathFailures then
		Navigator.cancel(nav)
		return "unreachable"
	end

	local progress = nav.progressPosition
	if not progress or Vec.flat(position, progress) >= settings.stuckDistance then
		nav.progressPosition = position
		nav.progressAt = now
	elseif now - nav.progressAt > settings.stuckSeconds then
		nav.stuck += 1
		nav.progressAt = now
		nav.waypoints = nil
		nav.clearResult = false
		nav.clearCheckedAt = now -- do not trust the straight line that got us stuck
		if nav.stuck > settings.maxStuck then
			Navigator.cancel(nav)
			return "unreachable"
		end
		env.jump()
	end

	if now - nav.clearCheckedAt >= settings.clearInterval then
		nav.clearCheckedAt = now
		nav.clearResult = env.clear(goal)
	end
	if nav.clearResult then
		nav.waypoints = nil
		env.move(goal, true)
		return "moving"
	end

	local pathGoal = nav.pathGoal
	local outdated = not nav.waypoints
		or (pathGoal ~= nil and Vec.flat(pathGoal, goal) > settings.replanDistance)
	if outdated and not nav.pending and now >= nav.nextRequestAt then
		nav.token += 1
		nav.pending = true
		nav.pathGoal = goal
		if env.requestPath(goal, nav.token) then
			nav.nextRequestAt = now + settings.replanInterval
		else
			nav.pending = false
		end
	end

	local waypoints = nav.waypoints
	while waypoints and nav.index <= #waypoints do
		local waypoint = waypoints[nav.index]
		if Vec.flat(position, waypoint) > settings.waypointRadius then
			env.move(waypoint, false)
			if waypoint.jump then
				env.jump()
			end
			return "moving"
		end
		nav.index += 1
	end
	nav.waypoints = nil
	return "waiting"
end

return Navigator
