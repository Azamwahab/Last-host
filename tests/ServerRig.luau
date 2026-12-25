-- One simulated server with one player, shared by the server specs. The player's client runs
-- the real client logic. Not evidence of behavior inside Roblox.
local Config = require("../src/shared/Config")
local Engine = require("./Engine")
local PossessionClient = require("../src/client/Core/PossessionClient")

local tests, checks = 0, 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end
local function equal(actual: any, expected: any, label: string)
	expect(actual == expected, `{label} (expected {expected}, got {actual})`)
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = deepCopy(item)
	end
	return result
end

-- A server with one player whose client runs the real client logic.
local function start(options: any): any
	local e = Engine.new(options)
	local rig: any = { e = e, notes = {}, sessions = {} }
	local GameSession = e.load("src/server/GameSession.luau")
	local open = GameSession.new
	GameSession.new = function(...)
		local session = open(...)
		table.insert(rig.sessions, session)
		return session
	end
	if options.prepare then
		options.prepare(e)
	end
	rig.client = PossessionClient.new({
		settings = Config.control,
		now = function()
			return e.time
		end,
		sendRequest = function(payload)
			e.remotes.RequestPossession:FireServer(rig.player, deepCopy(payload))
		end,
		sendQuery = function(payload)
			e.remotes.QueryPossession:FireServer(rig.player, deepCopy(payload))
		end,
		sendRestart = function(payload)
			e.remotes.RequestRestart:FireServer(rig.player, deepCopy(payload))
		end,
		notify = function(note)
			table.insert(rig.notes, note.kind)
		end,
	})
	e.receive = function(player, remote, payload)
		if remote == "PossessionEvent" and player == rig.player then
			rig.client:handle(deepCopy(payload))
		end
	end
	e.boot()
	rig.player = e.join("p1")
	-- A silent client has not started: it neither sends nor reacts.
	rig.silent = options.silent == true
	function rig.wake()
		rig.silent = false
		rig.client:start()
		e.drain()
	end
	if not rig.silent then
		rig.wake()
	end
	function rig.run(seconds: number)
		local finish = e.time + seconds
		while e.time < finish - 1e-6 do
			e.advance(math.min(0.1, finish - e.time))
			local character = rig.player.Character
			local bodyId = if character then character:GetAttribute("BodyId") else nil
			if not rig.silent then
				-- options.blind: the client runs, but its host's rig never arrives.
				rig.client:update(if options.blind then nil else bodyId, false)
			end
			e.drain()
		end
	end
	function rig.session(): any
		return rig.sessions[#rig.sessions]
	end
	function rig.phase(): string
		return rig.client.state.phase
	end
	function rig.kill()
		rig.player.Character:FindFirstChildOfClass("Humanoid").Health = 0
		e.drain()
	end
	-- Lets the rescue window pass.
	function rig.fail()
		rig.kill()
		rig.run(Config.possession.emergencyWindow + 0.3)
		equal(rig.phase(), "Failed", "mission failed")
	end
	function rig.clean(label: string)
		equal(#e.errors, 0, `{label}: script errors {e.errors[1] or ""}`)
	end
	return rig
end

local function test(name: string, run: (options: any) -> ())
	for _, deferred in { false, true } do
		local ok, err = pcall(run, { deferred = deferred })
		assert(ok, `{name} (deferred signals: {deferred}): {err}`)
	end
	tests += 1
end

return {
	Config = Config,
	expect = expect,
	equal = equal,
	start = start,
	test = test,
	summary = function(name: string)
		print(`{name}: {tests} scenarios, each with immediate and deferred signals, {checks} checks passed`)
	end,
}
