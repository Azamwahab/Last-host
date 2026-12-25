--!strict
--[[
	What each weapon looks like: a list of native parts around the grip. Looks only; damage,
	ammunition and cadence are in Config.weapons.

	Contract with everything that uses a held weapon: the model is called `modelName`, every
	part is welded to the right hand with -Z forward, and the Attachment `muzzleName` on the
	first part marks the end of the barrel. Shots still start at the body, not here.

	Status: native placeholder models, original to this project. No mesh asset is approved.
]]

export type Part = {
	name: string,
	size: { number },
	at: { number }, -- from the grip, in studs
	pitch: number?, -- degrees
	color: { number },
	material: string?,
	shape: string?,
}

export type Model = { parts: { Part }, muzzle: { number } }

local GUNMETAL = { 46, 50, 54 }
local STEEL = { 92, 98, 102 }
local DARK = { 26, 28, 30 }
local POLYMER = { 58, 62, 58 }
local WOOD = { 104, 74, 52 }
local OLIVE = { 86, 92, 74 }

local WeaponModels = {}

WeaponModels.modelName = "HostWeapon"
WeaponModels.muzzleName = "Muzzle"

WeaponModels.models = {
	Pistol = {
		muzzle = { 0, 0.42, -1.05 },
		parts = {
			{
				name = "Slide",
				size = { 0.24, 0.26, 1.3 },
				at = { 0, 0.44, -0.35 },
				color = GUNMETAL,
				material = "Metal",
			},
			{ name = "Frame", size = { 0.22, 0.16, 1.1 }, at = { 0, 0.24, -0.3 }, color = POLYMER },
			{
				name = "Grip",
				size = { 0.22, 0.75, 0.34 },
				at = { 0, -0.12, 0.12 },
				pitch = -14,
				color = DARK,
			},
			{ name = "Guard", size = { 0.1, 0.22, 0.34 }, at = { 0, 0.07, -0.26 }, color = POLYMER },
			{ name = "Barrel", size = { 0.12, 0.12, 0.12 }, at = { 0, 0.44, -1.02 }, color = DARK },
			{ name = "RearSight", size = { 0.16, 0.08, 0.08 }, at = { 0, 0.61, 0.2 }, color = DARK },
			{ name = "FrontSight", size = { 0.05, 0.08, 0.08 }, at = { 0, 0.61, -0.9 }, color = DARK },
			{ name = "Serrations", size = { 0.25, 0.2, 0.22 }, at = { 0, 0.44, 0.12 }, color = DARK },
		},
	},
	AssaultRifle = {
		muzzle = { 0, 0.4, -2.75 },
		parts = {
			{
				name = "Receiver",
				size = { 0.28, 0.42, 1.25 },
				at = { 0, 0.36, -0.35 },
				color = GUNMETAL,
				material = "Metal",
			},
			{ name = "Grip", size = { 0.22, 0.62, 0.28 }, at = { 0, -0.1, 0.08 }, pitch = -18, color = DARK },
			{ name = "Handguard", size = { 0.3, 0.34, 1 }, at = { 0, 0.38, -1.45 }, color = OLIVE },
			{
				name = "Barrel",
				size = { 0.13, 0.13, 0.8 },
				at = { 0, 0.4, -2.3 },
				color = STEEL,
				material = "Metal",
			},
			{ name = "Brake", size = { 0.19, 0.19, 0.24 }, at = { 0, 0.4, -2.64 }, color = DARK },
			{
				name = "Magazine",
				size = { 0.18, 0.8, 0.36 },
				at = { 0, -0.12, -0.62 },
				pitch = 12,
				color = DARK,
			},
			{ name = "StockTube", size = { 0.16, 0.18, 0.7 }, at = { 0, 0.38, 0.58 }, color = DARK },
			{ name = "Stock", size = { 0.24, 0.6, 0.5 }, at = { 0, 0.26, 1.05 }, color = OLIVE },
			{ name = "Rail", size = { 0.16, 0.06, 1.7 }, at = { 0, 0.6, -0.8 }, color = DARK },
			{ name = "RearSight", size = { 0.16, 0.2, 0.14 }, at = { 0, 0.72, 0.02 }, color = DARK },
			{ name = "FrontSight", size = { 0.08, 0.24, 0.1 }, at = { 0, 0.72, -1.8 }, color = DARK },
			{ name = "Guard", size = { 0.1, 0.18, 0.34 }, at = { 0, 0.08, -0.2 }, color = GUNMETAL },
		},
	},
	Shotgun = {
		muzzle = { 0, 0.44, -2.95 },
		parts = {
			{
				name = "Receiver",
				size = { 0.32, 0.46, 1.1 },
				at = { 0, 0.34, -0.3 },
				color = GUNMETAL,
				material = "Metal",
			},
			{
				name = "Grip",
				size = { 0.24, 0.5, 0.42 },
				at = { 0, 0, 0.24 },
				pitch = -34,
				color = WOOD,
				material = "Wood",
			},
			{
				name = "Stock",
				size = { 0.28, 0.52, 1.1 },
				at = { 0, 0.12, 0.95 },
				pitch = -8,
				color = WOOD,
				material = "Wood",
			},
			{ name = "ButtPad", size = { 0.3, 0.6, 0.12 }, at = { 0, 0.03, 1.52 }, pitch = -8, color = DARK },
			{
				name = "Barrel",
				size = { 0.2, 0.2, 2.1 },
				at = { 0, 0.46, -1.88 },
				color = STEEL,
				material = "Metal",
			},
			{
				name = "Tube",
				size = { 0.17, 0.17, 1.7 },
				at = { 0, 0.24, -1.65 },
				color = GUNMETAL,
				material = "Metal",
			},
			{
				name = "Pump",
				size = { 0.34, 0.32, 0.75 },
				at = { 0, 0.25, -1.5 },
				color = WOOD,
				material = "Wood",
			},
			{ name = "Bead", size = { 0.06, 0.08, 0.06 }, at = { 0, 0.6, -2.85 }, color = STEEL },
			{ name = "Port", size = { 0.33, 0.16, 0.42 }, at = { 0, 0.42, -0.35 }, color = DARK },
			{ name = "Guard", size = { 0.1, 0.2, 0.36 }, at = { 0, 0.04, -0.12 }, color = GUNMETAL },
		},
	},
} :: { [string]: Model }

return WeaponModels
