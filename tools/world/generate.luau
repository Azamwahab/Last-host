--[[
	Writes the map and the kit as Rojo models:

		lune run tools/world/generate           write src/world/*.model.json
		lune run tools/world/generate --check   fail if they are out of date

	This is authoring, not city generation: the same source always gives the same map, and
	the game only ever loads the result.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")

local Build = require("./Build")
local Kit = require("./Kit")
local Urban = require("./Urban")

local function kitSheet(): Build.Node
	local models = {}
	for index, model in Kit.catalogue() do
		local column, row = (index - 1) % 8, (index - 1) // 8
		table.insert(models, Build.place(model, column * 26 - 91, 0, row * 44 - 88))
	end
	return Build.model("UrbanKit", models)
end

local outputs = {
	["src/world/UrbanMap.model.json"] = Build.toJson(Urban.build()),
	["src/world/UrbanKit.model.json"] = Build.toJson(kitSheet()),
}
for path, content in outputs do
	if process.args[1] == "--check" then
		assert(
			fs.isFile(path) and fs.readFile(path) == content,
			`{path} is out of date: run lune run tools/world/generate`
		)
	else
		fs.writeFile(path, content)
	end
	local _, count = content:gsub('"className"', "")
	print(`{path}: {count} instances, {#content // 1024} KiB`)
end
