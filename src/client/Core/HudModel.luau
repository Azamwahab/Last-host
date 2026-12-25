--!strict
-- Turns client state into the text the HUD shows. Pure logic.

local PossessionClient = require("./PossessionClient")

export type Panel = {
	title: string,
	health: string,
	healthRatio: number,
	critical: boolean,
	infection: string,
	equipment: string,
}

export type Model = {
	host: Panel?,
	target: Panel?,
	possess: { state: "ready" | "cooldown" | "selecting" | "transferring" | "unavailable", label: string },
	notice: string?,
	targeting: boolean,
	hint: string,
}

local HudModel = {}

local CRITICAL_RATIO = 0.3

local CLASS_NAMES: { [string]: string } = {
	Civilian = "Civilian",
	PoliceOfficer = "Police Officer",
	Soldier = "Soldier",
}

local ITEM_NAMES: { [string]: string } = {
	Pistol = "Pistol",
	AssaultRifle = "Assault Rifle",
}

local MESSAGES: { [string]: string } = {
	NoTarget = "No eligible host in view",
	NotEmbodied = "No host under control",
	OnCooldown = "Possession recharging",
	OutOfRange = "Out of range",
	Obstructed = "No line of sight",
	TargetOccupied = "Host already controlled",
	TargetUnavailable = "Host unavailable",
	TargetNotFound = "Host no longer there",
	TargetChanged = "Host changed, try again",
	TargetIsSource = "Already in this host",
	ClassNotPermitted = "Host cannot be possessed",
	TransferInProgress = "Transfer in progress",
	TransferFailed = "Transfer failed",
	Timeout = "No response from server",
	Dead = "Host lost",
	Removed = "Host lost",
	SourceLost = "Host lost",
	RollbackFailed = "Link unstable, recovering",
}

function HudModel.message(code: string): string
	return MESSAGES[code] or "Possession unavailable"
end

local function panel(summary: PossessionClient.Summary, health: number): Panel
	local items: { string } = {}
	for _, item in summary.equipment do
		local name = ITEM_NAMES[item] or item
		local rounds = summary.ammo[item]
		table.insert(items, if rounds then `{name}  {rounds}` else name)
	end
	local ratio = math.clamp(health / summary.maxHealth, 0, 1)
	return {
		title = CLASS_NAMES[summary.classId] or summary.classId,
		health = `HP {math.ceil(health)} / {summary.maxHealth}`,
		healthRatio = ratio,
		critical = ratio <= CRITICAL_RATIO,
		infection = `Infection {math.floor(summary.infection)}%`,
		equipment = if #items > 0 then table.concat(items, ", ") else "Unarmed",
	}
end

-- liveHealth is the replicated Humanoid health of the controlled rig, when available.
function HudModel.build(
	state: PossessionClient.State,
	cooldown: number,
	liveHealth: number?,
	isTouch: boolean
): Model
	local possess: any
	if state.pending then
		possess = { state = "transferring", label = "LINKING" }
	elseif state.phase ~= "Active" then
		possess = { state = "unavailable", label = if state.phase == "Syncing" then "SYNCING" else "NO LINK" }
	elseif cooldown > 0 then
		possess = { state = "cooldown", label = string.format("%.1fs", cooldown) }
	elseif state.targeting.open then
		possess = { state = "selecting", label = "CONFIRM" }
	else
		possess = { state = "ready", label = "POSSESS" }
	end

	local host = if state.body then panel(state.body, liveHealth or state.body.health) else nil
	local selected = state.targeting.selectedId
	local summary = if selected then state.targeting.targets[selected] else nil

	local notice = if state.notice then HudModel.message(state.notice.code) else nil
	if state.phase == "Faulted" or (state.phase == "Disembodied" and state.hadBody) then
		notice = notice or "Control lost. Restart the session if it does not return."
	elseif state.phase == "Disembodied" then
		notice = notice or "Preparing host"
	end

	local hint = ""
	if state.targeting.open then
		if #state.targeting.order == 0 then
			notice = notice or "Searching for a visible host"
		end
		hint = if isTouch then "" else "Q confirm   C next   X cancel"
	elseif possess.state == "ready" and not isTouch then
		hint = "Q possess"
	end

	return {
		host = host,
		target = if summary then panel(summary, summary.health) else nil,
		possess = possess,
		notice = notice,
		targeting = state.targeting.open,
		hint = hint,
	}
end

return HudModel
