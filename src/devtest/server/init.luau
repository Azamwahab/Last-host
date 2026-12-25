--!strict
--[[
	Studio-only possession test bench. Spawns one host per test case and prints body state
	after every event. It adds no remotes: test clients use the ordinary request path.
]]

local RunService = game:GetService("RunService")

local DevTest = {}

type Case = {
	marker: string,
	classId: string,
	options: { [string]: any },
	controlled: boolean?,
}

-- Slot number = position in this list. Unusual values make state resets easy to spot.
local CASES: { Case } = {
	{
		marker = "Human_Open_A",
		classId = "Soldier",
		options = { health = 97, infection = 12, ammo = { AssaultRifle = 17 } },
	},
	{ marker = "Human_Open_B", classId = "Civilian", options = { health = 61 } },
	{ marker = "Human_Occluded", classId = "Civilian", options = { health = 62 } },
	{
		marker = "Human_Unavailable",
		classId = "Civilian",
		options = { health = 63, unavailableReason = "Disabled" },
	},
	{ marker = "Human_Controlled", classId = "PoliceOfficer", options = { health = 64 }, controlled = true },
}

local function dump(session: any)
	for _, body in session.registry:all() do
		local state = body.state
		local ammo = {}
		for name, count in state.ammo do
			table.insert(ammo, `{name}={count}`)
		end
		print(
			`  {body.id:match("B%d+$")} {body.classId} {body.controller.kind} gen={body.generation}`
				.. ` hp={state.health}/{state.maxHealth} infection={state.infection} ammo=[{table.concat(ammo, ",")}]`
		)
	end
end

function DevTest.start(session: any, markers: Instance)
	assert(RunService:IsStudio(), "DevTest must not run outside Studio")

	session.onEvent = function(_, event)
		if event.type == "Snapshot" or event.type == "Targets" then
			return
		end
		print(`[DevTest] {event.type} {event.code or ""} request={event.requestId or "-"}`)
		if event.type ~= "TransferRejected" then
			dump(session)
		end
	end

	for slot, case in CASES do
		local marker = markers:FindFirstChild(case.marker) :: BasePart
		local body = session:spawnHost(case.classId, marker.Position, case.options)
		if body then
			body.handle:SetAttribute("TestSlot", slot)
			if case.controlled then
				-- A stand-in controller, so the body counts as occupied.
				session.registry:assignPlayer(body.id, "DevTest:Occupant")
			end
		else
			warn(`[DevTest] host for {case.marker} was not created`)
		end
	end
	print("[DevTest] ready: keys 1-5 possess a test host, 0 starting body, R replay, B burst")
end

return DevTest
