--[[
	A small stand-in for a Roblox server, enough to run the real server scripts: instances,
	signals, a virtual clock and scheduler, rays against axis-aligned walls. It exists to
	find leaked connections, threads and rigs across restarts. It copies documented
	behavior only roughly and proves nothing about the real engine.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local Engine = {}

-- With deferred signals, handlers run after the code that fired them, as in new places.
function Engine.new(options: { deferred: boolean, devTest: boolean? }): any
	local engine: any = {
		time = 1000,
		rigDelay = 0.05,
		pathDelay = 0.2,
		rigsRequested = 0,
		rigFails = nil, -- (count) -> boolean
		connections = 0, -- alive, on anything
		warnings = {},
		prints = {},
		errors = {},
		sent = {}, -- { player, remote, payload }
	}

	-- Scheduler ------------------------------------------------------------------------
	local sleeping: { any } = {}
	local ready: { any } = {}
	local sequence = 0

	local function resume(thread: thread, ...: any)
		local ok, err = coroutine.resume(thread, ...)
		if not ok then
			table.insert(engine.errors, `{err}\n{debug.traceback(thread)}`)
		end
	end
	local task = {}
	function task.spawn(run: any, ...: any): thread
		local thread = if type(run) == "thread" then run else coroutine.create(run)
		resume(thread, ...)
		return thread
	end
	function task.defer(run: any, ...: any): thread
		local thread = if type(run) == "thread" then run else coroutine.create(run)
		table.insert(ready, { thread = thread, args = table.pack(...) })
		return thread
	end
	function task.wait(seconds: number?): number
		sequence += 1
		local started = engine.time
		table.insert(sleeping, {
			at = started + math.max(seconds or 0, 1 / 60),
			order = sequence,
			thread = coroutine.running(),
		})
		coroutine.yield()
		return engine.time - started
	end
	function task.delay(seconds: number, run: any, ...: any): thread
		local args = table.pack(...)
		return task.spawn(function()
			task.wait(seconds)
			run(table.unpack(args, 1, args.n))
		end)
	end
	engine.task = task

	local function drain()
		while #ready > 0 do
			local item = table.remove(ready, 1)
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
	end
	engine.drain = drain

	function engine.sleepers(): number
		return #sleeping
	end

	-- Signals --------------------------------------------------------------------------
	local function newSignal(): any
		local signal: any = { _list = {} }
		function signal:Connect(run)
			local connection: any = { Connected = true }
			function connection:Disconnect()
				if self.Connected then
					self.Connected = false
					engine.connections -= 1
					table.remove(signal._list, table.find(signal._list, connection) :: number)
				end
			end
			connection._run = run
			engine.connections += 1
			table.insert(signal._list, connection)
			return connection
		end
		function signal:_fire(...)
			for _, connection in table.clone(self._list) do
				if options.deferred then
					task.defer(function(...)
						if connection.Connected then
							connection._run(...)
						end
					end, ...)
				elseif connection.Connected then
					task.spawn(connection._run, ...)
				end
			end
		end
		function signal:_clear()
			for _, connection in table.clone(self._list) do
				connection:Disconnect()
			end
		end
		return signal
	end

	-- Instances ------------------------------------------------------------------------
	local PARENTS: { [string]: string } = {
		Part = "BasePart",
		ModuleScript = "LuaSourceContainer",
		Script = "BaseScript",
	}
	local methods: any = {}
	local metatable: any = {}
	local raw: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
	local workspace: any

	local function signalOf(object: any, name: string): any
		local data = raw[object]
		local signal = data.signals[name]
		if not signal then
			signal = newSignal()
			data.signals[name] = signal
		end
		return signal
	end
	local SIGNALS = {
		AncestryChanged = true,
		DescendantAdded = true,
		HealthChanged = true,
		Died = true,
		OnServerEvent = true,
		PlayerAdded = true,
		PlayerRemoving = true,
	}

	local function create(className: string): any
		local object = setmetatable({}, metatable)
		raw[object] = {
			children = {},
			signals = {},
			attributes = {},
			props = { ClassName = className, Name = className },
		}
		if className == "Part" then
			raw[object].props.CFrame = CFrame.new(0, 0, 0)
			raw[object].props.Anchored = false
		end
		return object
	end
	engine.create = create

	function methods:GetChildren()
		return table.clone(raw[self].children)
	end
	function methods:GetDescendants()
		local list = {}
		local function visit(node: any)
			for _, child in raw[node].children do
				table.insert(list, child)
				visit(child)
			end
		end
		visit(self)
		return list
	end
	function methods:FindFirstChild(name)
		for _, child in raw[self].children do
			if raw[child].props.Name == name then
				return child
			end
		end
		return nil
	end
	function methods:WaitForChild(name)
		return assert(self:FindFirstChild(name), `{self.Name} has no {name}`)
	end
	function methods:FindFirstChildOfClass(name)
		for _, child in raw[self].children do
			if raw[child].props.ClassName == name then
				return child
			end
		end
		return nil
	end
	function methods:IsA(name)
		local class = raw[self].props.ClassName
		return class == name or PARENTS[class] == name or name == "Instance"
	end
	function methods:IsDescendantOf(other)
		local node = raw[self].props.Parent
		while node do
			if node == other then
				return true
			end
			node = raw[node].props.Parent
		end
		return false
	end
	function methods:SetAttribute(name, value)
		raw[self].attributes[name] = value
	end
	function methods:GetAttribute(name)
		return raw[self].attributes[name]
	end

	local function setParent(object: any, parent: any)
		local data = raw[object]
		assert(not data.destroyed or parent == nil, `{data.props.Name} was destroyed`)
		local old = data.props.Parent
		if old == parent then
			return
		end
		if old then
			local siblings = raw[old].children
			table.remove(siblings, table.find(siblings, object) :: number)
		end
		data.props.Parent = parent
		if parent then
			table.insert(raw[parent].children, object)
			local node = parent
			while node do
				if raw[node].signals.DescendantAdded then
					raw[node].signals.DescendantAdded:_fire(object)
				end
				node = raw[node].props.Parent
			end
		end
		local moved = object:GetDescendants()
		table.insert(moved, 1, object)
		for _, item in moved do
			if raw[item].signals.AncestryChanged then
				raw[item].signals.AncestryChanged:_fire(object, parent)
			end
		end
	end

	function methods:Destroy()
		if raw[self].destroyed then
			return
		end
		local all = self:GetDescendants()
		setParent(self, nil)
		table.insert(all, self)
		for _, item in all do
			raw[item].destroyed = true
			for _, signal in raw[item].signals do
				signal:_clear()
			end
		end
		for _, child in self:GetChildren() do
			child:Destroy()
		end
	end

	-- Parts and rigs
	function methods:CanSetNetworkOwnership()
		if not self:IsDescendantOf(workspace) then
			return false, "not in Workspace"
		end
		return not self.Anchored, "anchored"
	end
	function methods:SetNetworkOwner(player)
		assert(self:CanSetNetworkOwnership())
		assert(not engine.ownershipFails, "network ownership refused")
		raw[self].owner = player
	end
	function methods:GetNetworkOwner()
		return raw[self].owner
	end
	function methods:PivotTo(cframe)
		local root = self:FindFirstChild("HumanoidRootPart")
		local shift = cframe.Position - root.CFrame.Position
		for _, part in self:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = CFrame.new(part.CFrame.Position + shift)
			end
		end
	end
	function methods:MoveTo(goal)
		raw[self].goal = goal
	end
	function methods:Move() end
	function methods:GetPlayingAnimationTracks()
		return {}
	end
	function methods:FireClient(player, payload)
		assert(player.Parent, "player has left")
		table.insert(engine.sent, { player = player, remote = self.Name, payload = payload })
		if engine.receive then
			engine.receive(player, self.Name, payload)
		end
	end
	function methods:FireAllClients() end
	-- What a client would do.
	function methods:FireServer(player, payload)
		signalOf(self, "OnServerEvent"):_fire(player, payload)
	end

	function metatable.__index(self, key)
		local data = raw[self]
		if SIGNALS[key] then
			return signalOf(self, key)
		elseif methods[key] then
			return methods[key]
		elseif key == "Position" and data.props.ClassName == "Part" then
			return data.props.CFrame.Position
		end
		local value = data.props[key]
		if value == nil and key ~= "Parent" then
			return self:FindFirstChild(key)
		end
		return value
	end
	function metatable.__newindex(self, key, value)
		local data = raw[self]
		if key == "Parent" then
			setParent(self, value)
		elseif key == "Health" and data.props.ClassName == "Humanoid" then
			local before = data.props.Health
			local health = math.clamp(value, 0, data.props.MaxHealth or 100)
			data.props.Health = health
			if before ~= health then
				signalOf(self, "HealthChanged"):_fire(health)
				if health == 0 and self:IsDescendantOf(workspace) and not data.dead then
					data.dead = true
					signalOf(self, "Died"):_fire()
				end
			end
		else
			data.props[key] = value
		end
	end
	function metatable.__tostring(self)
		return raw[self].props.Name
	end

	-- Services -------------------------------------------------------------------------
	local services: any = {}
	local function service(name: string): any
		local object = create("Folder")
		object.Name = name
		services[name] = object
		return object
	end
	workspace = service("Workspace")
	engine.workspace = workspace
	local walls: { any } = {}
	engine.walls = walls

	local function raycast(from: any, delta: any): any
		for _, wall in walls do
			local enter, exit, hit = 0, 1, true
			for _, axis in { "X", "Y", "Z" } do
				local low, high = wall.low[axis], wall.high[axis]
				if delta[axis] == 0 then
					hit = hit and from[axis] >= low and from[axis] <= high
				else
					local a, b = (low - from[axis]) / delta[axis], (high - from[axis]) / delta[axis]
					enter, exit = math.max(enter, math.min(a, b)), math.min(exit, math.max(a, b))
				end
			end
			if hit and enter <= exit then
				return { Instance = wall, Position = from + delta * enter, Distance = delta.Magnitude * enter }
			end
		end
		return nil
	end
	rawset(workspace, "Raycast", function(_, from, delta)
		return raycast(from, delta)
	end)
	rawset(workspace, "Blockcast", function(_, at, _, delta)
		return raycast(at.Position, delta)
	end)

	local players = service("Players")
	players.CharacterAutoLoads = false
	rawset(players, "GetPlayers", function(self)
		return self:GetChildren()
	end)
	rawset(players, "CreateHumanoidModelFromDescriptionAsync", function()
		engine.rigsRequested += 1
		local number = engine.rigsRequested
		task.wait(engine.rigDelay)
		if engine.rigFails and engine.rigFails(number) then
			error("rig service is unavailable")
		end
		local model = create("Model")
		for name, height in { HumanoidRootPart = 0, UpperTorso = 0.5, RightHand = 0, Head = 1.5 } do
			local part = create("Part")
			part.Name = name
			part.CFrame = CFrame.new(0, height, 0)
			part.Parent = model
		end
		local humanoid = create("Humanoid")
		humanoid.RigType = "R15"
		humanoid.MaxHealth, humanoid.Health = 100, 100
		humanoid.Parent = model
		local script = create("Script")
		script.Name = "Health"
		script.Parent = model
		return model
	end)
	local physics = service("PhysicsService")
	local groups: { [string]: boolean } = {}
	rawset(physics, "IsCollisionGroupRegistered", function(_, name)
		return groups[name] == true
	end)
	rawset(physics, "RegisterCollisionGroup", function(_, name)
		assert(not groups[name], "registered twice")
		groups[name] = true
	end)
	rawset(physics, "CollisionGroupSetCollidable", function() end)
	local guid = 0
	rawset(service("HttpService"), "GenerateGUID", function()
		guid += 1
		return `session-{guid}`
	end)
	rawset(service("RunService"), "IsStudio", function()
		return options.devTest == true
	end)
	rawset(service("PathfindingService"), "CreatePath", function()
		local path: any = {}
		function path:ComputeAsync(from, to)
			engine.pathsRunning = (engine.pathsRunning or 0) + 1
			task.wait(engine.pathDelay)
			engine.pathsRunning -= 1
			self.Status = "Success"
			self.list = { { Position = from, Action = "Walk" }, { Position = to, Action = "Walk" } }
		end
		function path:GetWaypoints()
			return self.list
		end
		return path
	end)

	-- Source tree
	local storage = service("ReplicatedStorage")
	local scripts = service("ServerScriptService")
	local sourceOf: { [any]: string } = {}
	local function folder(name: string, parent: any): any
		local object = create("Folder")
		object.Name = name
		object.Parent = parent
		return object
	end
	local function mount(directory: string, parent: any)
		for _, entry in fs.readDir(directory) do
			local path = `{directory}/{entry}`
			if fs.isDir(path) then
				mount(path, folder(entry, parent))
			else
				local module = create("ModuleScript")
				module.Name = entry:gsub("%.server%.luau$", ""):gsub("%.luau$", "")
				module.Parent = parent
				sourceOf[module] = path
			end
		end
	end
	mount("src/shared", folder("LastHostShared", storage))
	local server = folder("LastHostServer", scripts)
	mount("src/server", server)
	if options.devTest then
		local dev = create("ModuleScript")
		dev.Name = "DevTest"
		dev.Parent = server
		sourceOf[dev] = "src/devtest/server/init.luau"
	end
	local remotes = folder("LastHostRemotes", storage)
	for _, name in
		{
			"RequestPossession",
			"PossessionEvent",
			"QueryPossession",
			"RequestRestart",
			"RequestCombat",
			"CombatEvent",
		}
	do
		local remote = create("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
	engine.remotes = remotes

	local game: any = {}
	function game:GetService(name)
		return assert(services[name], `no service {name}`)
	end
	function game:BindToClose(run)
		engine.shutdown = run
	end

	local enums: any = setmetatable({}, {
		__index = function(_, _)
			return setmetatable({}, {
				__index = function(_, item)
					return item
				end,
			})
		end,
	})
	local clock = setmetatable({
		clock = function()
			return engine.time
		end,
	}, { __index = os })

	local loaded: { [string]: any } = {}
	local run: (path: string) -> any
	local function requireFrom(module: any): (any) -> any
		return function(target: any): any
			local found = target
			if type(target) == "string" then
				found = module.Parent
				for _, step in target:split("/") do
					if step == ".." then
						found = found.Parent
					elseif step ~= "." then
						found = found:WaitForChild(step)
					end
				end
			end
			local path = assert(sourceOf[found], `cannot require {target}`)
			if loaded[path] == nil then
				loaded[path] = run(path)
			end
			return loaded[path]
		end
	end
	-- luau.load yields, so every script is compiled before the clock starts.
	local chunks: { [string]: () -> any } = {}
	function run(path: string): any
		return chunks[path]()
	end
	local function compile(path: string, module: any)
		local environment: any = setmetatable({
			game = game,
			workspace = workspace,
			script = module,
			require = requireFrom(module),
			task = task,
			os = clock,
			Enum = enums,
			Vector3 = Vector3,
			CFrame = CFrame,
			Color3 = roblox.Color3,
			Instance = { new = create },
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Random = {
				new = function()
					local value = 0
					return {
						NextNumber = function()
							value = (value * 137 + 41) % 1009
							return value / 1009
						end,
					}
				end,
			},
			warn = function(message)
				table.insert(engine.warnings, message)
			end,
			print = function(message)
				table.insert(engine.prints, message)
			end,
		}, { __index = getfenv() })
		chunks[path] = luau.load(fs.readFile(path), { debugName = path, environment = environment }) :: any
	end
	for module, path in sourceOf do
		compile(path, module)
	end

	-- Fixture: open ground, with a wall that hides one marker from the spawn.
	local fixture = folder("TestFixture", workspace)
	local function part(name: string, position: any, parent: any)
		local object = create("Part")
		object.Name = name
		object.Anchored = true
		object.CFrame = CFrame.new(position)
		object.Parent = parent
	end
	part("SafeSpawn", Vector3.new(0, 0.5, 40), fixture)
	local markers = folder("Markers", fixture)
	for name, position in
		{
			Human_Open_A = Vector3.new(0, 3, 10),
			Human_Open_B = Vector3.new(0, 3, -70),
			Human_Occluded = Vector3.new(-30, 3, 10),
			Human_Unavailable = Vector3.new(14, 3, 10),
			Human_Controlled = Vector3.new(20, 3, 14),
			Zombie_North = Vector3.new(0, 3, -40),
			Zombie_East = Vector3.new(40, 3, 0),
			Zombie_Near = Vector3.new(3, 3, 10),
		}
	do
		part(name, position, markers)
	end
	table.insert(walls, { low = Vector3.new(-34, 0, 20), high = Vector3.new(-14, 12, 22) })

	function engine.boot()
		task.spawn(run, "src/server/Bootstrap.server.luau")
		drain()
	end

	function engine.join(name: string): any
		local player = create("Player")
		player.Name = name
		player.UserId = #players:GetChildren() + 1
		player.Parent = players
		signalOf(players, "PlayerAdded"):_fire(player)
		drain()
		return player
	end
	function engine.leave(player: any)
		signalOf(players, "PlayerRemoving"):_fire(player)
		drain()
		player.Parent = nil
		drain()
	end

	-- Runs everything due within the given time, walking rigs as it goes.
	local function walk(seconds: number)
		for _, hosts in workspace:GetChildren() do
			for _, model in if hosts.Name == "Hosts" then hosts:GetChildren() else {} do
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				local root = model:FindFirstChild("HumanoidRootPart")
				local goal = humanoid and raw[humanoid].goal
				if goal and root and humanoid.Health > 0 then
					local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
					local step = math.min((humanoid.WalkSpeed or 16) * seconds, flat.Magnitude)
					if step > 0.01 then
						model:PivotTo(CFrame.new(root.Position + flat.Unit * step))
					end
				end
			end
		end
	end
	function engine.advance(seconds: number)
		local finish = engine.time + seconds
		while true do
			local nextIndex = nil
			for index, item in sleeping do
				local best = if nextIndex then sleeping[nextIndex] else nil
				if
					item.at <= finish
					and (not best or item.at < best.at or (item.at == best.at and item.order < best.order))
				then
					nextIndex = index
				end
			end
			local item = if nextIndex then table.remove(sleeping, nextIndex) else nil
			local time = if item then item.at else finish
			walk(time - engine.time)
			engine.time = time
			if not item then
				break
			end
			resume(item.thread)
			drain()
		end
	end

	-- What a restart must not accumulate.
	function engine.census(): { [string]: number }
		local folders, rigs = 0, 0
		for _, child in workspace:GetChildren() do
			if child.Name == "Hosts" then
				folders += 1
				rigs += #child:GetChildren()
			end
		end
		local handlers = 0
		for _, remote in remotes:GetChildren() do
			local signal = raw[remote].signals.OnServerEvent
			handlers += if signal then #signal._list else 0
		end
		return {
			folders = folders,
			rigs = rigs,
			handlers = handlers,
			connections = engine.connections,
			threads = #sleeping,
		}
	end

	engine.scripts = scripts
	return engine
end

return Engine
