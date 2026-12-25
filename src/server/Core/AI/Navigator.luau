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
	levelHeight: number,
	waypointRadius: number,
	replanInterval: number,
	replanDistance: number,
	clearInterval: number,
	stuckSeconds: number,
	waitSeconds: number,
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
	waiting: boolean, -- standing still because there is no route yet
	stuck: number,
	failures: number,
}

export type Status = "idle" | "arrived" | "moving" | "waiting" | "unreachable"

local Navigator = {}

-- Within this distance on the ground and on the same floor.
local function near(settings: Settings, a: Vec.Vec, b: Vec.Vec, radius: number): boolean
	return Vec.flat(a, b) <= radius and math.abs(a.y - b.y) <= settings.levelHeight
end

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
		waiting = false,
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
	nav.waiting = false
	nav.stuck = 0
	nav.failures = 0
end

-- A moving target may be updated often; the route is kept until it has moved far enough.
function Navigator.setGoal(nav: Nav, settings: Settings, goal: Vec.Vec)
	local previous = nav.goal
	if previous and Vec.distance(previous, goal) > settings.replanDistance then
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
	if now - nav.clearCheckedAt >= settings.clearInterval then
		nav.clearCheckedAt = now
		nav.clearResult = env.clear(goal)
	end
	-- Beside the goal but behind a wall, a window or a rail is not there yet.
	if nav.clearResult and near(settings, position, goal, settings.arriveRadius) then
		nav.progressPosition = nil
		nav.stuck = 0
		return "arrived"
	end
	if nav.failures >= settings.maxPathFailures then
		Navigator.cancel(nav)
		return "unreachable"
	end

	-- A crowd shares few path computations, so waiting for one is not yet being stuck.
	if nav.waiting and (nav.waypoints or nav.clearResult) then
		nav.waiting = false
		nav.progressAt = now
	end
	local patience = if nav.waiting then settings.waitSeconds else settings.stuckSeconds
	local progress = nav.progressPosition
	if not progress or Vec.distance(position, progress) >= settings.stuckDistance then
		nav.progressPosition = position
		nav.progressAt = now
	elseif now - nav.progressAt > patience then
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

	if nav.clearResult then
		nav.waypoints = nil
		env.move(goal, true)
		return "moving"
	end

	local pathGoal = nav.pathGoal
	local outdated = not nav.waypoints
		or (pathGoal ~= nil and Vec.distance(pathGoal, goal) > settings.replanDistance)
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
		if not near(settings, position, waypoint, settings.waypointRadius) then
			env.move(waypoint, false)
			if waypoint.jump then
				env.jump()
			end
			return "moving"
		end
		nav.index += 1
	end
	nav.waypoints = nil
	nav.waiting = true
	return "waiting"
end

return Navigator
