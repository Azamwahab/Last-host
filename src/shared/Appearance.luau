--!strict
--[[
	How each host looks, kept apart from what it can do: nothing here has health, armour,
	speed or damage. A body gets one AppearanceId when it is made and keeps it through
	possession, dormancy and death.

	Everyone is a standard R15 rig. Outfits are layered native parts that follow the limbs,
	because no clothing, face or accessory asset is approved yet; `clothing` is where such
	asset IDs go. See ASSET_MANIFEST.md.
]]

export type Color = { number } -- r, g, b from 0 to 255

--[[
	A piece worn on one limb. Its size is the limb's size times `scale`, and `offset` counts
	half limb sizes from the limb's centre, so it fits any R15 proportions. A head is taken
	as 1.2 studs each way, because the head part of a rig may be larger than what it shows.
]]
export type Piece = {
	name: string,
	limb: string,
	scale: { number },
	offset: { number }?,
	turn: { number }?, -- degrees
	color: Color,
	material: string?,
	small: boolean?, -- may be left out by the Low visual tier
}

-- Approved asset IDs only, see ASSET_MANIFEST.md.
export type Clothing = { shirt: number?, pants: number?, face: number? }

export type Look = {
	id: string,
	classId: string, -- who may wear it
	role: string, -- what the person was, kept if they are ever infected
	infected: boolean,
	skin: Color,
	shirt: Color,
	sleeves: Color?, -- lower arms; skin if absent
	trousers: Color,
	boots: Color,
	gloves: Color?,
	pieces: { Piece },
	posture: { [string]: { number } }?, -- joint -> degrees
	clothing: Clothing?,
	-- For a later phase: the look this person would keep as an infected.
	infectedLook: string?,
}

local SKIN: { [string]: Color } = {
	fair = { 193, 161, 140 },
	tan = { 161, 124, 101 },
	brown = { 122, 88, 70 },
	olive = { 178, 146, 118 },
	-- Infected
	ash = { 154, 161, 139 },
	gray = { 156, 168, 169 },
	dull = { 176, 170, 145 },
	umber = { 129, 127, 112 },
	moss = { 125, 137, 118 },
}
local HAIR: { [string]: Color } = {
	black = { 34, 32, 32 },
	brown = { 72, 54, 42 },
	gray = { 120, 118, 114 },
	auburn = { 92, 56, 40 },
}
local NAVY: Color = { 52, 71, 91 }
local NAVY_DARK: Color = { 38, 48, 62 }
local SILVER: Color = { 183, 191, 195 }
local OLIVE: Color = { 91, 101, 81 }
local WEBBING: Color = { 130, 124, 98 }
local BLACK: Color = { 30, 32, 34 }
local LEATHER: Color = { 62, 50, 42 }
local EYE: Color = { 197, 200, 180 }
local SHADE: Color = { 74, 80, 72 }
local STAIN: Color = { 78, 66, 58 }

local function piece(name: string, limb: string, scale: { number }, color: Color, extra: any?): Piece
	local result: any = { name = name, limb = limb, scale = scale, color = color }
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

local function join(...: { Piece }): { Piece }
	local list: { Piece } = {}
	for _, group in { ... } do
		for _, item in group do
			table.insert(list, item)
		end
	end
	return list
end

-- What is left of an outfit on an infected: no small pieces, because there are many of them.
local function worn(pieces: { Piece }): { Piece }
	local list: { Piece } = {}
	for _, item in pieces do
		if not item.small then
			table.insert(list, item)
		end
	end
	return list
end

-- Wardrobe -------------------------------------------------------------------------------

local function hair(color: Color, long: boolean?): { Piece }
	local pieces = {
		piece("Hair", "Head", { 1.07, 0.33, 1.08 }, color, { offset = { 0, 0.72, 0 } }),
		piece("HairBack", "Head", { 1.07, if long then 0.92 else 0.58, 0.25 }, color, {
			offset = { 0, if long then 0 else 0.25, 0.85 },
		}),
	}
	return pieces
end

local function boots(color: Color): { Piece }
	return {
		piece("BootR", "RightLowerLeg", { 1.08, 0.36, 1.1 }, color, { offset = { 0, -0.62, 0 } }),
		piece("BootL", "LeftLowerLeg", { 1.08, 0.36, 1.1 }, color, { offset = { 0, -0.62, 0 } }),
	}
end

local function belt(color: Color): { Piece }
	return { piece("Belt", "LowerTorso", { 1.06, 0.7, 1.12 }, color, { offset = { 0, 0.2, 0 } }) }
end

-- The parts of a service uniform that survive its owner.
local function patrol(cloth: Color, badge: Color): { Piece }
	return join(belt(BLACK), {
		piece("Collar", "UpperTorso", { 0.62, 0.12, 1.08 }, NAVY_DARK, { offset = { 0, 0.94, 0 } }),
		piece(
			"Placket",
			"UpperTorso",
			{ 0.05, 0.86, 0.04 },
			NAVY_DARK,
			{ offset = { 0, 0, -1.02 }, small = true }
		),
		piece("Badge", "UpperTorso", { 0.13, 0.17, 0.06 }, badge, {
			offset = { 0.5, 0.42, -1.04 },
			material = "Metal",
		}),
		piece(
			"PatchR",
			"RightUpperArm",
			{ 1.06, 0.26, 0.6 },
			SILVER,
			{ offset = { 0, 0.42, 0 }, small = true }
		),
		piece(
			"PatchL",
			"LeftUpperArm",
			{ 1.06, 0.26, 0.6 },
			SILVER,
			{ offset = { 0, 0.42, 0 }, small = true }
		),
		piece("Holster", "RightUpperLeg", { 0.24, 0.5, 0.55 }, BLACK, { offset = { 1.1, 0.5, 0 } }),
		piece(
			"Radio",
			"UpperTorso",
			{ 0.14, 0.26, 0.14 },
			BLACK,
			{ offset = { -0.62, 0.5, -1.08 }, small = true }
		),
		piece(
			"CuffsR",
			"RightLowerArm",
			{ 1.06, 0.2, 1.06 },
			cloth,
			{ offset = { 0, 0.8, 0 }, small = true }
		),
	})
end

local function patrolCap(): { Piece }
	return {
		piece("Cap", "Head", { 1.17, 0.28, 1.13 }, NAVY_DARK, { offset = { 0, 0.82, 0 } }),
		piece("CapBand", "Head", { 1.2, 0.08, 1.16 }, BLACK, { offset = { 0, 0.62, 0 }, small = true }),
		piece("CapPeak", "Head", { 0.87, 0.07, 0.35 }, BLACK, { offset = { 0, 0.57, -1.25 } }),
	}
end

local function vest(color: Color, pouches: Color): { Piece }
	return {
		piece(
			"Vest",
			"UpperTorso",
			{ 1.07, 0.8, 1.26 },
			color,
			{ offset = { 0, -0.08, 0 }, material = "Fabric" }
		),
		piece(
			"PouchA",
			"UpperTorso",
			{ 0.24, 0.26, 0.24 },
			pouches,
			{ offset = { -0.5, -0.5, -1.45 }, material = "Fabric" }
		),
		piece(
			"PouchB",
			"UpperTorso",
			{ 0.24, 0.26, 0.24 },
			pouches,
			{ offset = { 0, -0.5, -1.45 }, material = "Fabric" }
		),
		piece(
			"PouchC",
			"UpperTorso",
			{ 0.24, 0.26, 0.24 },
			pouches,
			{ offset = { 0.5, -0.5, -1.45 }, material = "Fabric", small = true }
		),
	}
end

local function helmet(color: Color): { Piece }
	return {
		piece("Helmet", "Head", { 1.23, 0.47, 1.2 }, color, { offset = { 0, 0.65, 0.03 } }),
		piece(
			"HelmetRim",
			"Head",
			{ 1.3, 0.08, 1.27 },
			WEBBING,
			{ offset = { 0, 0.25, 0.03 }, small = true }
		),
	}
end

local function backpack(color: Color): { Piece }
	return {
		piece(
			"Backpack",
			"UpperTorso",
			{ 0.72, 0.74, 0.5 },
			color,
			{ offset = { 0, 0, 1.5 }, material = "Fabric" }
		),
		piece(
			"Straps",
			"UpperTorso",
			{ 0.72, 0.9, 1.06 },
			LEATHER,
			{ offset = { 0, 0.12, 0 }, small = true }
		),
	}
end

local function jacket(color: Color, inner: Color): { Piece }
	return {
		piece("Jacket", "UpperTorso", { 1.05, 1.02, 1.12 }, color, { material = "Fabric" }),
		piece("ShirtFront", "UpperTorso", { 0.26, 1, 0.06 }, inner, { offset = { 0, 0, -1.14 } }),
		piece(
			"Hem",
			"LowerTorso",
			{ 1.05, 0.7, 1.12 },
			color,
			{ offset = { 0, 0.5, 0 }, material = "Fabric" }
		),
	}
end

--[[
	An infected face: sunken sockets with pale eyes and a slack jaw. It is suggestion, not
	gore, and it replaces the default smile, which HostFactory removes.
]]
local function sickFace(scarred: boolean?): { Piece }
	local pieces = {
		piece("SocketR", "Head", { 0.28, 0.2, 0.04 }, SHADE, { offset = { 0.4, 0.1, -1 } }),
		piece("SocketL", "Head", { 0.28, 0.2, 0.04 }, SHADE, { offset = { -0.4, 0.1, -1 } }),
		piece("EyeR", "Head", { 0.13, 0.08, 0.04 }, EYE, { offset = { 0.4, 0.08, -1.03 } }),
		piece("EyeL", "Head", { 0.13, 0.08, 0.04 }, EYE, { offset = { -0.4, 0.08, -1.03 } }),
		piece(
			"Mouth",
			"Head",
			{ 0.37, 0.13, 0.04 },
			SHADE,
			{ offset = { 0.03, -0.42, -1 }, turn = { 0, 0, 7 } }
		),
	}
	if scarred then
		table.insert(
			pieces,
			piece(
				"Vein",
				"Head",
				{ 0.07, 0.42, 0.03 },
				SHADE,
				{ offset = { 0.73, -0.08, -1 }, turn = { 0, 0, 18 }, small = true }
			)
		)
	end
	return pieces
end

local function torn(color: Color): { Piece }
	return {
		piece("Tear", "UpperTorso", { 0.3, 0.34, 0.04 }, color, {
			offset = { -0.34, -0.36, -1.02 },
			turn = { 0, 0, -16 },
		}),
		piece("TearLeg", "LeftUpperLeg", { 0.5, 0.24, 0.04 }, color, {
			offset = { 0, -0.3, -1.02 },
			turn = { 0, 0, 9 },
			small = true,
		}),
	}
end

-- Four ways to stand wrongly. Degrees added to the resting joints.
local STOOP =
	{ Waist = { -14, 0, 0 }, Neck = { -8, 0, 11 }, RightShoulder = { 16, 0, 0 }, LeftShoulder = { 8, 0, 0 } }
local LEAN =
	{ Waist = { -9, 6, 5 }, Neck = { 6, 0, -14 }, RightShoulder = { 6, 0, 0 }, LeftShoulder = { 26, 0, 0 } }
local HUNCH =
	{ Waist = { -22, 0, -3 }, Neck = { 14, 0, 6 }, RightShoulder = { 22, 0, 0 }, LeftShoulder = { 22, 0, 0 } }
local SAG = {
	Waist = { -11, -8, 0 },
	Neck = { -16, 0, -6 },
	RightShoulder = { 30, 0, 0 },
	LeftShoulder = { 4, 0, 0 },
}

-- Looks ----------------------------------------------------------------------------------

local looks: { Look } = {
	{
		id = "POLICE_PATROL_A",
		classId = "PoliceOfficer",
		role = "PoliceOfficer",
		infected = false,
		skin = SKIN.fair,
		shirt = NAVY,
		sleeves = NAVY,
		trousers = NAVY_DARK,
		boots = BLACK,
		pieces = join(patrol(NAVY, SILVER), patrolCap(), boots(BLACK)),
		infectedLook = "WALKER_POLICE_A",
	},
	{
		id = "POLICE_PATROL_B",
		classId = "PoliceOfficer",
		role = "PoliceOfficer",
		infected = false,
		skin = SKIN.brown,
		shirt = NAVY,
		trousers = NAVY_DARK,
		boots = BLACK,
		pieces = join(patrol(NAVY, SILVER), hair(HAIR.black), vest(NAVY_DARK, BLACK), boots(BLACK)),
		infectedLook = "WALKER_POLICE_A",
	},
	{
		id = "SOLDIER_FIELD_A",
		classId = "Soldier",
		role = "Soldier",
		infected = false,
		skin = SKIN.tan,
		shirt = OLIVE,
		sleeves = OLIVE,
		trousers = { 74, 78, 64 },
		boots = LEATHER,
		gloves = BLACK,
		pieces = join(vest(WEBBING, OLIVE), helmet({ 82, 90, 70 }), belt(WEBBING), boots(LEATHER)),
		infectedLook = "WALKER_SOLDIER_A",
	},
	{
		id = "SOLDIER_FIELD_B",
		classId = "Soldier",
		role = "Soldier",
		infected = false,
		skin = SKIN.fair,
		shirt = { 98, 104, 86 },
		sleeves = { 98, 104, 86 },
		trousers = { 80, 82, 66 },
		boots = BLACK,
		gloves = LEATHER,
		pieces = join(vest({ 104, 102, 82 }, WEBBING), helmet({ 96, 98, 78 }), backpack(OLIVE), boots(BLACK)),
		infectedLook = "WALKER_SOLDIER_A",
	},
	{
		id = "CIVILIAN_A",
		classId = "Civilian",
		role = "Civilian",
		infected = false,
		skin = SKIN.olive,
		shirt = { 168, 158, 138 },
		sleeves = { 110, 72, 66 },
		trousers = { 70, 84, 102 },
		boots = LEATHER,
		pieces = join(jacket({ 110, 72, 66 }, { 196, 188, 170 }), hair(HAIR.brown), boots(LEATHER)),
		infectedLook = "WALKER_CIVILIAN_A",
	},
	{
		id = "CIVILIAN_B",
		classId = "Civilian",
		role = "Civilian",
		infected = false,
		skin = SKIN.brown,
		shirt = { 176, 142, 84 },
		sleeves = { 176, 142, 84 },
		trousers = { 62, 62, 66 },
		boots = { 120, 116, 108 },
		pieces = join(
			hair(HAIR.black, true),
			backpack({ 74, 92, 86 }),
			belt(LEATHER),
			boots({ 120, 116, 108 })
		),
		infectedLook = "WALKER_CIVILIAN_B",
	},
	{
		id = "CIVILIAN_C",
		classId = "Civilian",
		role = "Civilian",
		infected = false,
		skin = SKIN.fair,
		shirt = { 122, 134, 142 },
		trousers = { 112, 98, 78 },
		boots = { 70, 66, 62 },
		pieces = join(hair(HAIR.gray), {
			piece("Cardigan", "UpperTorso", { 1.05, 1.02, 1.1 }, { 92, 104, 92 }, { material = "Fabric" }),
			piece(
				"ShirtFront",
				"UpperTorso",
				{ 0.34, 1, 0.06 },
				{ 206, 202, 190 },
				{ offset = { 0, 0, -1.12 } }
			),
		}, belt(LEATHER)),
		infectedLook = "WALKER_CIVILIAN_C",
	},
	{
		id = "CIVILIAN_D",
		classId = "Civilian",
		role = "Civilian",
		infected = false,
		skin = SKIN.tan,
		shirt = { 84, 98, 120 },
		sleeves = { 84, 98, 120 },
		trousers = { 48, 52, 60 },
		boots = { 160, 156, 148 },
		pieces = join({
			piece(
				"Hood",
				"UpperTorso",
				{ 0.7, 0.26, 0.5 },
				{ 74, 86, 106 },
				{ offset = { 0, 0.86, 1.1 }, material = "Fabric" }
			),
			piece(
				"Pocket",
				"LowerTorso",
				{ 0.6, 0.9, 0.06 },
				{ 74, 86, 106 },
				{ offset = { 0, 0.4, -1.04 } }
			),
			piece(
				"Beanie",
				"Head",
				{ 1.17, 0.37, 1.13 },
				{ 120, 82, 60 },
				{ offset = { 0, 0.7, 0.03 }, material = "Fabric" }
			),
		}, boots({ 160, 156, 148 })),
		infectedLook = "WALKER_CIVILIAN_D",
	},

	-- Infected civilians
	{
		id = "WALKER_CIVILIAN_A",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.ash,
		shirt = { 132, 116, 106 },
		sleeves = { 104, 82, 76 },
		trousers = { 72, 82, 84 },
		boots = LEATHER,
		pieces = worn(join(sickFace(true), jacket({ 104, 82, 76 }, { 148, 142, 128 }), hair(HAIR.brown))),
		posture = STOOP,
	},
	{
		id = "WALKER_CIVILIAN_B",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.gray,
		shirt = { 128, 116, 92 },
		trousers = { 58, 60, 62 },
		boots = { 86, 84, 80 },
		pieces = worn(join(sickFace(), torn(SKIN.gray), hair(HAIR.black, true))),
		posture = LEAN,
	},
	{
		id = "WALKER_CIVILIAN_C",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.dull,
		shirt = { 98, 104, 98 },
		sleeves = { 98, 104, 98 },
		trousers = { 92, 84, 72 },
		boots = { 58, 54, 52 },
		pieces = worn(join(sickFace(true), torn({ 150, 146, 134 }), hair(HAIR.gray), belt(LEATHER))),
		posture = HUNCH,
	},
	{
		id = "WALKER_CIVILIAN_D",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.moss,
		shirt = { 78, 88, 102 },
		sleeves = { 78, 88, 102 },
		trousers = { 52, 54, 58 },
		boots = { 112, 108, 102 },
		pieces = worn(join(sickFace(), {
			piece(
				"Hood",
				"UpperTorso",
				{ 0.7, 0.26, 0.5 },
				{ 66, 74, 88 },
				{ offset = { 0, 0.86, 1.1 }, material = "Fabric" }
			),
			piece(
				"Stain",
				"UpperTorso",
				{ 0.46, 0.3, 0.04 },
				STAIN,
				{ offset = { 0.2, 0.3, -1.02 }, turn = { 0, 0, 12 } }
			),
		})),
		posture = SAG,
	},
	{
		id = "WALKER_CIVILIAN_E",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.umber,
		shirt = { 150, 144, 130 },
		trousers = { 66, 74, 86 },
		boots = LEATHER,
		pieces = worn(join(sickFace(true), {
			piece(
				"Apron",
				"UpperTorso",
				{ 0.72, 0.9, 0.06 },
				{ 96, 78, 60 },
				{ offset = { 0, -0.1, -1.05 } }
			),
			piece(
				"ApronSkirt",
				"LowerTorso",
				{ 0.8, 2.2, 0.08 },
				{ 96, 78, 60 },
				{ offset = { 0, -1, -1.06 } }
			),
		}, hair(HAIR.auburn))),
		posture = LEAN,
	},
	{
		id = "WALKER_CIVILIAN_F",
		classId = "Walker",
		role = "Civilian",
		infected = true,
		skin = SKIN.ash,
		shirt = { 86, 74, 88 },
		sleeves = { 86, 74, 88 },
		trousers = { 78, 72, 64 },
		boots = BLACK,
		pieces = worn(join(sickFace(), backpack({ 84, 80, 66 }), torn(SKIN.ash))),
		posture = STOOP,
	},
	-- Infected in uniform. They look it and nothing more: the class decides health.
	{
		id = "WALKER_POLICE_A",
		classId = "Walker",
		role = "PoliceOfficer",
		infected = true,
		skin = SKIN.gray,
		shirt = { 60, 74, 90 },
		sleeves = { 60, 74, 90 },
		trousers = { 46, 54, 64 },
		boots = BLACK,
		pieces = worn(join(sickFace(true), patrol({ 60, 74, 90 }, { 140, 146, 148 }), torn(SKIN.gray))),
		posture = HUNCH,
	},
	{
		id = "WALKER_SOLDIER_A",
		classId = "Walker",
		role = "Soldier",
		infected = true,
		skin = SKIN.moss,
		shirt = { 86, 92, 76 },
		sleeves = { 86, 92, 76 },
		trousers = { 70, 72, 60 },
		boots = LEATHER,
		pieces = worn(join(sickFace(), vest({ 104, 100, 82 }, { 86, 92, 76 }), belt({ 104, 100, 82 }))),
		posture = SAG,
	},
	{
		id = "WALKER_MEDIC_A",
		classId = "Walker",
		role = "Medic",
		infected = true,
		skin = SKIN.dull,
		shirt = { 132, 146, 146 },
		trousers = { 110, 124, 126 },
		boots = { 92, 92, 90 },
		pieces = worn(join(sickFace(true), {
			piece(
				"Scrubs",
				"UpperTorso",
				{ 0.4, 0.3, 0.05 },
				{ 112, 126, 126 },
				{ offset = { 0, 0.72, -1.02 } }
			),
			piece(
				"Tag",
				"UpperTorso",
				{ 0.14, 0.2, 0.05 },
				{ 206, 204, 194 },
				{ offset = { 0.46, 0.1, -1.05 } }
			),
			piece(
				"Stain",
				"UpperTorso",
				{ 0.5, 0.36, 0.04 },
				STAIN,
				{ offset = { -0.2, -0.3, -1.02 }, turn = { 0, 0, -20 } }
			),
		}, hair(HAIR.brown))),
		posture = STOOP,
	},
}

local byId: { [string]: Look } = {}
local byClass: { [string]: { Look } } = {}
for _, look in looks do
	assert(not byId[look.id], `appearance {look.id} is defined twice`)
	byId[look.id] = look
	byClass[look.classId] = byClass[look.classId] or {}
	table.insert(byClass[look.classId], look)
end

local Appearance = {}

Appearance.attribute = "AppearanceId"
Appearance.outfitName = "Outfit"

function Appearance.get(id: string): Look?
	return byId[id]
end

function Appearance.forClass(classId: string): { Look }
	return byClass[classId] or {}
end

function Appearance.all(): { Look }
	return looks
end

-- The same number always gives the same look, so nobody changes clothes on the way.
function Appearance.pick(classId: string, number: number): Look?
	local choices = byClass[classId]
	return if choices then choices[(number - 1) % #choices + 1] else nil
end

return Appearance
