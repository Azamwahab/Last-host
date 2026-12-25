-- Checks the looks of hosts and weapons as data. How they look is for Studio to show.
local Appearance = require("../src/shared/Appearance")
local Config = require("../src/shared/Config")
local VisualQuality = require("../src/client/Core/VisualQuality")
local WeaponModels = require("../src/shared/WeaponModels")

local checks = 0
local function expect(condition: any, label: string)
	assert(condition, "FAILED: " .. label)
	checks += 1
end

local LIMBS = { Head = true, UpperTorso = true, LowerTorso = true }
for _, side in { "Left", "Right" } do
	for _, limb in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		LIMBS[side .. limb] = true
	end
end
local JOINTS = { Waist = true, Neck = true, RightShoulder = true, LeftShoulder = true }

local function isColor(value: any): boolean
	if type(value) ~= "table" or #value ~= 3 then
		return false
	end
	for _, channel in value do
		if channel < 0 or channel > 255 or channel % 1 ~= 0 then
			return false
		end
	end
	return true
end
local function difference(a: any, b: any): number
	return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3])
end
local function triple(value: any): boolean
	return value == nil or (type(value) == "table" and #value == 3)
end

-- Looks ----------------------------------------------------------------------------------
local FIELDS = {
	id = true,
	classId = true,
	role = true,
	infected = true,
	skin = true,
	shirt = true,
	sleeves = true,
	trousers = true,
	boots = true,
	gloves = true,
	pieces = true,
	posture = true,
	clothing = true,
	infectedLook = true,
}
for _, look in Appearance.all() do
	local class = Config.hostClasses[look.classId]
	expect(class, `{look.id} belongs to a class`)
	expect(look.infected == (class.faction == "Infected"), `{look.id} faction`)
	-- Looks must never carry gameplay values: a uniform is not armour.
	for key in look :: any do
		expect(FIELDS[key], `{look.id}.{key} is appearance only`)
	end
	for _, key in { "skin", "shirt", "trousers", "boots" } do
		expect(isColor((look :: any)[key]), `{look.id}.{key}`)
	end
	expect(look.clothing == nil, `{look.id} names no asset, because none is approved`)
	local names = {}
	for _, piece in look.pieces do
		expect(LIMBS[piece.limb], `{look.id}.{piece.name} is worn on a standard R15 limb`)
		expect(not names[piece.name], `{look.id}.{piece.name} once`)
		names[piece.name] = true
		expect(triple(piece.scale) and #piece.scale == 3 and isColor(piece.color), `{look.id}.{piece.name}`)
		expect(triple(piece.offset) and triple(piece.turn), `{look.id}.{piece.name} placement`)
	end
	for joint, angles in look.posture or {} do
		expect(JOINTS[joint] and #angles == 3, `{look.id} posture {joint}`)
	end
	local limit = if look.infected then 12 else 20
	expect(#look.pieces <= limit, `{look.id} has {#look.pieces} extra parts`)
	if look.infected then
		expect(look.posture ~= nil and names.EyeL and names.Mouth, `{look.id} reads as infected`)
		expect(look.skin[2] >= look.skin[1] - 6, `{look.id} has discoloured skin`)
	else
		local after = look.infectedLook and Appearance.get(look.infectedLook)
		expect(after and after.infected and after.role == look.role, `{look.id} keeps its role if infected`)
	end
	expect(Appearance.get(look.id) == look, `{look.id} lookup`)
end
expect(#Appearance.forClass("Walker") >= 8, "enough infected looks for a crowd")
expect(#Appearance.forClass("Civilian") >= 4, "civilian variety")
expect(#Appearance.forClass("PoliceOfficer") >= 2 and #Appearance.forClass("Soldier") >= 2, "uniform variety")
local roles = {}
for _, look in Appearance.forClass("Walker") do
	roles[look.role] = (roles[look.role] or 0) + 1
end
expect(roles.Civilian and roles.PoliceOfficer and roles.Soldier, "civilian and uniformed infected")
expect(Appearance.pick("Walker", 1) == Appearance.pick("Walker", 1), "the same number, the same look")
expect(Appearance.pick("Walker", 1) ~= Appearance.pick("Walker", 2), "neighbours differ")
expect(Appearance.pick("Nobody", 1) == nil, "unknown class")
-- Roles must be told apart at a distance.
local police, soldier = Appearance.forClass("PoliceOfficer")[1], Appearance.forClass("Soldier")[1]
expect(difference(police.shirt, soldier.shirt) > 60, "police and soldier differ")
local civilians = Appearance.forClass("Civilian")
for a = 1, #civilians do
	for b = a + 1, #civilians do
		local gap = difference(civilians[a].shirt, civilians[b].shirt)
			+ difference(civilians[a].trousers, civilians[b].trousers)
		expect(gap > 60, `{civilians[a].id} and {civilians[b].id} differ`)
	end
end

-- Weapons --------------------------------------------------------------------------------
local lengths: { [string]: number } = {}
for weaponId in Config.weapons do
	local model = WeaponModels.models[weaponId]
	expect(model, `{weaponId} has a model`)
	expect(#model.parts >= 6 and #model.parts <= 14, `{weaponId} has {#model.parts} parts`)
	local front, back, names = math.huge, -math.huge, {}
	for _, part in model.parts do
		expect(#part.size == 3 and #part.at == 3 and isColor(part.color), `{weaponId}.{part.name}`)
		front = math.min(front, part.at[3] - part.size[3] / 2)
		back = math.max(back, part.at[3] + part.size[3] / 2)
		names[part.name] = part
	end
	lengths[weaponId] = back - front
	expect(names.Grip and names.Barrel, `{weaponId} has a grip and a barrel`)
	local muzzle, barrel = model.muzzle, names.Barrel
	expect(math.abs(muzzle[3] - front) < 0.15, `{weaponId} muzzle is at its front end`)
	expect(math.abs(muzzle[2] - barrel.at[2]) < 0.06 and muzzle[1] == 0, `{weaponId} muzzle is on the barrel`)
	expect(names.Grip.at[3] > barrel.at[3], `{weaponId} points away from the hand`)
end
for weaponId in WeaponModels.models do
	expect(Config.weapons[weaponId], `{weaponId} exists in the game`)
end
expect(lengths.Pistol < 2 and lengths.AssaultRifle > 3 and lengths.Shotgun > 3.5, "sizes tell them apart")

-- Client tiers ---------------------------------------------------------------------------
local quality = VisualQuality.new(Config.visualQuality, "High")
local function frames(delta: number, seconds: number): boolean
	local changed = false
	for _ = 1, math.ceil(seconds / delta) do
		changed = quality:frame(delta) or changed
	end
	return changed
end
expect(not frames(1 / 60, 60), "smooth stays High")
expect(not frames(1 / 20, 3), "a short dip changes nothing")
expect(not frames(1 / 60, 10), "and is forgotten")
quality:frame(5)
expect(quality.tier == "High", "a pause is not a slow frame")
expect(frames(1 / 20, 12) and quality.tier == "Low", "slow for long drops to Low")
expect(not frames(1 / 60, 60) and quality.tier == "Low", "and stays there")
local near = VisualQuality.nearest({ a = 5, b = 1, c = 9 }, 2)
expect(near.a and near.b and not near.c, "nearest lamps")

print(`appearance.spec: {checks} checks passed`)
