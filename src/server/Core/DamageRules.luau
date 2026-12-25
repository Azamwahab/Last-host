--!strict
-- Who may damage whom, and by how much. Controllers are read at the moment of damage.

local HostRegistry = require("./HostRegistry")

export type Settings = {
	playerHumanToInfected: number,
	infectedToPlayerHuman: number,
	aiHumanToInfected: number,
	infectedToAiHuman: number,
}

local DamageRules = {}

function DamageRules.multiplier(
	settings: Settings,
	attacker: HostRegistry.Body,
	attackerFaction: string,
	target: HostRegistry.Body,
	targetFaction: string
): number
	if attackerFaction == "Human" and targetFaction == "Infected" then
		return if attacker.controller.kind == "Player"
			then settings.playerHumanToInfected
			else settings.aiHumanToInfected
	elseif attackerFaction == "Infected" and targetFaction == "Human" then
		return if target.controller.kind == "Player"
			then settings.infectedToPlayerHuman
			else settings.infectedToAiHuman
	end
	return 0 -- no damage within a faction
end

return DamageRules
