--!strict
-- Turns client state into the text the HUD shows. Pure logic.

local CombatClient = require("./CombatClient")
local PossessionClient = require("./PossessionClient")

export type Panel = {
	title: string,
	health: string,
	healthRatio: number,
	critical: boolean,
	infection: string,
	equipment: string,
}

export type Weapon = {
	name: string,
	ammo: string,
	status: string,
	reloadFraction: number,
	low: boolean,
	canSwitch: boolean,
}

export type Emergency = { title: string, countdown: string, fraction: number, detail: string }

-- One line of what to do, how long, and how many are left.
export type Objective = { title: string, clock: string, detail: string, urgent: boolean }

export type ResultPanel = {
	won: boolean,
	title: string,
	cause: string,
	stats: { { label: string, value: string } },
	button: string,
	busy: boolean,
	status: string,
}

export type Model = {
	host: Panel?,
	weapon: Weapon?,
	hurt: boolean,
	marker: ("hit" | "kill")?,
	spreadDegrees: number,
	target: Panel?,
	emergency: Emergency?,
	objective: Objective?,
	result: ResultPanel?,
	cancelLabel: string,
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
	Shotgun = "Shotgun",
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
	Empty = "Magazine empty",
	NoReserve = "No ammunition left",
	InvalidAim = "Cannot fire there",
	Unavailable = "Weapon unavailable",
	EmergencyActive = "Host lost, choose another",
	NoEmergency = "Too late, link closed",
	EmergencyExpired = "Too late, link closed",
	RunOver = "Mission is over",
	PositionUnverified = "Position not confirmed, wait a moment",
	RestartInProgress = "Restart already running",
	SessionMismatch = "Session changed, updating",
	NotFinished = "Mission is still running",
	NotOwner = "Only the first player can restart",
	OthersActive = "Another player is still alive",
	RestartFailed = "Restart failed, try again",
}

local CAUSES: { [string]: string } = {
	EmergencyExpired = "No new host was reached in time",
	HostRemoved = "The host left the area",
	LinkLost = "The link could not be restored",
	StartFailed = "The mission could not be set up",
	Survived = "You held out until the end",
	AllDefeated = "Every infected has been defeated",
}

function HudModel.message(code: string): string
	return MESSAGES[code] or "Possession unavailable"
end

local function weaponPanel(display: CombatClient.Display): Weapon?
	local id = display.weapon
	if not id then
		return nil
	end
	local reloading = display.reloadRemaining
	local status = ""
	if reloading then
		status = string.format("RELOADING %.1fs", reloading)
	elseif display.magazine == 0 then
		status = if display.reserve > 0 then "RELOAD" else "NO AMMO"
	end
	return {
		name = ITEM_NAMES[id] or id,
		ammo = `{display.magazine} / {display.reserve}`,
		status = status,
		reloadFraction = display.reloadFraction,
		low = display.magazine == 0,
		canSwitch = display.canSwitch,
	}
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

local function clock(seconds: number): string
	local whole = math.floor(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function resultPanel(state: PossessionClient.State): ResultPanel?
	local result = state.result
	local won = state.phase == "Completed"
	if not (won or state.phase == "Failed") or not result then
		return nil
	end
	local busy = state.restartSentAt ~= nil
	return {
		won = won,
		title = if won then "MISSION COMPLETE" else "MISSION FAILED",
		cause = CAUSES[result.cause] or (if won then "The outbreak is survived" else "Consciousness lost"),
		stats = {
			{ label = "Survived", value = clock(result.survivedSeconds) },
			{ label = "Infected defeated", value = tostring(result.infectedDefeated) },
			{ label = "Possessions", value = tostring(result.possessions) },
			{ label = "Emergency rescues", value = tostring(result.rescues) },
			{ label = "Survivors left", value = tostring(result.survivors) },
		},
		button = if busy then "RESTARTING" else "RESTART",
		busy = busy,
		status = if state.notice then HudModel.message(state.notice.code) else "",
	}
end

local LAST_SECONDS = 30

-- Not shown during a rescue, whose card takes the same place.
local function objectivePanel(state: PossessionClient.State, remaining: number): Objective?
	local mission = state.mission
	if not mission or state.phase ~= "Active" then
		return nil
	end
	local waiting = mission.state == "Waiting"
	return {
		title = "SURVIVE THE OUTBREAK",
		-- Rounded up, so it reaches zero only when the time is really up.
		clock = clock(math.ceil(remaining)),
		detail = if waiting then "Stand by" else `{mission.infectedLeft} infected left`,
		urgent = not waiting and remaining <= LAST_SECONDS,
	}
end

local function emergencyPanel(
	state: PossessionClient.State,
	remaining: number,
	missionRemaining: number
): Emergency?
	local emergency = state.emergency
	if state.phase ~= "Emergency" or not emergency then
		return nil
	end
	local count = #state.targeting.order
	local detail: string
	if state.pending then
		detail = "Linking"
	elseif remaining <= 0 then
		detail = "Link closing"
	elseif count == 0 then
		detail = "No host in reach"
	else
		detail = if count == 1 then "1 host in reach" else `{count} hosts in reach`
	end
	-- Time can run out during a rescue. The mission then depends on that rescue alone.
	local mission = state.mission
	if mission and mission.state == "Running" and missionRemaining <= 0 then
		detail = `Last link: {detail:lower()}`
	end
	return {
		title = "! HOST LOST",
		countdown = string.format("%.1f", remaining),
		fraction = math.clamp(remaining / emergency.window, 0, 1),
		detail = detail,
	}
end

-- combat carries the newest server values for the controlled body; emergencyRemaining and
-- missionRemaining are the client's estimates and only shown.
function HudModel.build(
	state: PossessionClient.State,
	cooldown: number,
	combat: CombatClient.Display?,
	isTouch: boolean,
	emergencyRemaining: number?,
	missionRemaining: number?
): Model
	local emergency = emergencyPanel(state, emergencyRemaining or 0, missionRemaining or 0)
	local result = resultPanel(state)
	local possess: any
	if state.pending then
		possess = { state = "transferring", label = "LINKING" }
	elseif emergency then
		possess = if state.targeting.selectedId
			then { state = "selecting", label = "LINK" }
			else { state = "unavailable", label = "NO HOST" }
	elseif state.phase ~= "Active" then
		possess = { state = "unavailable", label = if state.phase == "Syncing" then "SYNCING" else "NO LINK" }
	elseif cooldown > 0 then
		possess = { state = "cooldown", label = string.format("%.1fs", cooldown) }
	elseif state.targeting.open then
		possess = { state = "selecting", label = "CONFIRM" }
	else
		possess = { state = "ready", label = "POSSESS" }
	end

	local host = if state.body
		then panel(state.body, if combat then combat.health else state.body.health)
		else nil
	local selected = state.targeting.selectedId
	local summary = if selected then state.targeting.targets[selected] else nil

	local notice = if state.notice then HudModel.message(state.notice.code) else nil
	if state.phase == "Faulted" then
		notice = notice or "Control lost, recovering"
	elseif state.phase == "Disembodied" then
		notice = notice or "Preparing host"
	end

	if combat and combat.notice then
		notice = notice or HudModel.message(combat.notice)
	end

	local hint = ""
	if result then
		notice = nil -- the panel shows it
	elseif emergency then
		hint = if isTouch or #state.targeting.order == 0 then "" else "Q link   C next   X best"
	elseif state.targeting.open then
		if #state.targeting.order == 0 then
			notice = notice or "Searching for a visible host"
		end
		hint = if isTouch then "" else "Q confirm   C next   X cancel"
	elseif possess.state == "ready" and not isTouch then
		hint = "Q possess"
	end

	return {
		host = host,
		weapon = if combat and host then weaponPanel(combat) else nil,
		hurt = combat ~= nil and combat.hurt,
		marker = if combat then combat.marker else nil,
		spreadDegrees = if combat then combat.spreadDegrees else 0,
		target = if summary then panel(summary, summary.health) else nil,
		emergency = emergency,
		objective = objectivePanel(state, missionRemaining or 0),
		result = result,
		cancelLabel = if emergency then "BEST" else "✕",
		possess = possess,
		notice = notice,
		targeting = state.targeting.open,
		hint = hint,
	}
end

return HudModel
