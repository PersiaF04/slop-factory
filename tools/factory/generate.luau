-- Turns a validated spec into a game's files: Config.luau (the spec as a Luau table), its
-- Localization.csv (player-facing strings for Roblox translation) and a Rojo project that
-- reuses the template's code with the game's Config swapped in.
local fs = require("@lune/fs")
local Localization = require("./localization")

local Generate = {}

-- Deterministic Luau literal: keys sorted, arrays in order, tabs for indentation;
-- flat tables that fit in 100 columns stay on one line. `lead` counts what precedes the value
-- on its line (`key = `), so the whole line with its trailing comma fits too.
local function literal(value: any, depth: number, lead: number?): string
	if type(value) == "string" then
		return string.format("%q", value)
	elseif type(value) == "number" then
		-- %d overflows past 2^63 (#975's 1e30 zones); tostring round-trips any double.
		local whole = value % 1 == 0 and math.abs(value) < 2 ^ 53
		return if whole then string.format("%d", value) else tostring(value)
	elseif type(value) ~= "table" then
		return tostring(value)
	end
	local parts, flat = {}, true
	if #value > 0 then
		for _, item in ipairs(value) do
			table.insert(parts, literal(item, depth + 1))
			flat = flat and type(item) ~= "table"
		end
	else
		local keys = {}
		for key in value do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			table.insert(parts, `{key} = {literal(value[key], depth + 1, #tostring(key) + 3)}`)
			flat = flat and type(value[key]) ~= "table"
		end
	end
	local line = `\{ {table.concat(parts, ", ")} }`
	if #parts == 0 then
		return "{}"
	elseif flat and #line + 4 * (depth + 1) <= 100 and 4 * depth + (lead or 0) + #line < 100 then
		return line
	end
	local pad = string.rep("\t", depth + 1)
	return `\{\n{pad}{table.concat(parts, `,\n{pad}`)},\n{string.rep("\t", depth)}}`
end
Generate.literal = literal

-- The spec's `streaming` block (#1569) becomes Workspace properties on the generated
-- place; absent, only StreamingEnabled is set and the engine's defaults hold.
local function streamingProps(spec: any): string
	local s = spec.streaming
	if s == nil then
		return ""
	end
	local props = {}
	for _, pair in
		{ { "StreamingTargetRadius", s.targetRadius }, { "StreamingMinRadius", s.minRadius } }
	do
		if pair[2] then
			table.insert(props, `"{pair[1]}": {pair[2]}`)
		end
	end
	if s.mode then
		table.insert(props, `"ModelStreamingMode": "{s.mode}"`)
	end
	if s.behavior then
		table.insert(props, `"ModelStreamingBehavior": "{s.behavior}"`)
	end
	if s.integrity then
		table.insert(props, `"StreamingIntegrityMode": "{s.integrity}"`)
	end
	return if #props > 0 then `, {table.concat(props, ", ")}` else ""
end

function Generate.files(template: string, spec: any, specPath: string): { [string]: string }
	spec.saveVersion = spec.saveVersion or 1
	local root = `../../templates/{template}/src`
	local shared = {}
	for _, file in fs.readDir(`templates/{template}/src/shared`) do
		local name = string.match(file, "^(.+)%.luau$")
		if name and name ~= "Config" then
			table.insert(shared, `        "{name}": \{ "$path": "{root}/shared/{file}" },`)
		end
	end
	table.sort(shared)
	-- A game's own pieces beside its spec: each `assets/<Name>` folder (models, meshes) goes
	-- to ReplicatedStorage.<Name>, each `client/<Name>.client.luau` runs on players, and each
	-- `shared/<Name>.luau` joins the template's shared modules in the same folder.
	local folder = string.match(specPath, "^(.*)/[^/]+$") or "."
	local assets, clients = {}, {}
	if fs.isDir(`{folder}/shared`) then
		local gameShared = {}
		for _, file in fs.readDir(`{folder}/shared`) do
			local name = string.match(file, "^(.+)%.luau$")
			if name then
				table.insert(gameShared, `        "{name}": \{ "$path": "shared/{file}" },`)
			end
		end
		table.sort(gameShared)
		for _, entry in gameShared do
			table.insert(shared, entry)
		end
	end
	if fs.isDir(`{folder}/assets`) then
		for _, name in fs.readDir(`{folder}/assets`) do
			if fs.isDir(`{folder}/assets/{name}`) then
				table.insert(assets, `,\n      "{name}": \{ "$path": "assets/{name}" }`)
			end
		end
	end
	if fs.isDir(`{folder}/client`) then
		for _, file in fs.readDir(`{folder}/client`) do
			local name = string.match(file, "^(.+)%.client%.luau$")
			if name then
				table.insert(clients, `,\n      "{name}": \{ "$path": "client/{file}" }`)
			end
		end
	end
	-- A game's hand-built map: each `map/<Name>.rbxm` joins Workspace as <Name>, so every
	-- build, the Dev publish included, carries it.
	local maps = {}
	if fs.isDir(`{folder}/map`) then
		for _, file in fs.readDir(`{folder}/map`) do
			local name = string.match(file, "^(.+)%.rbxm$")
			if name then
				table.insert(maps, `, "{name}": \{ "$path": "map/{file}" }`)
			end
		end
	end
	table.sort(assets)
	table.sort(clients)
	table.sort(maps)
	-- The game's uploaded sound ids (spec assets.sfx) become SoundService `sfx_<cue>`
	-- attributes, which framework Sfx and the game's own scripts read; no ids, no node.
	local sounds = ""
	local sfx = spec.assets and spec.assets.sfx
	if type(sfx) == "table" and next(sfx) then
		local keys = {}
		for key in sfx do
			table.insert(keys, key)
		end
		table.sort(keys)
		local attrs = {}
		for _, key in keys do
			table.insert(attrs, `"sfx_{key}": {string.format("%d", sfx[key])}`)
		end
		sounds = `\n    "SoundService": \{ "$attributes": \{ {table.concat(attrs, ", ")} } },`
	end
	local players = `\{ "Client": \{ "$path": "{root}/client" } }`
	if #clients > 0 then
		players = `\{\n      "Client": \{ "$path": "{root}/client" }{table.concat(clients)}\n    }`
	end
	-- A template's src/first folder is its ReplicatedFirst script (loading screen, #1165).
	local first = ""
	if fs.isDir(`templates/{template}/src/first`) then
		-- #1427: the uploaded torn-paper cloud reaches the loader as an attribute, since
		-- ReplicatedFirst runs before Config replicates; no id, no attribute.
		-- The game's title rides along too: on a client game.Name is just "Game".
		local cloud = spec.assets and tonumber(spec.assets.paperCloud) or 0
		local panel = spec.assets and tonumber(spec.assets.paperPanel) or 0
		local title = string.gsub(spec.name or spec.slug, '["\\]', "")
		local cloudAttr = if cloud > 0 then `, "paperCloud": {string.format("%d", cloud)}` else ""
		local panelAttr = if panel > 0 then `, "paperPanel": {string.format("%d", panel)}` else ""
		local attrs = `, "$attributes": \{ "title": "{title}"{cloudAttr}{panelAttr} }`
		first = `,\n    "ReplicatedFirst": \{ "First": \{ "$path": "{root}/first"{attrs} } }`
	end
	local project = table.concat({
		"{",
		`  "name": "{spec.slug}",`,
		'  "tree": {',
		'    "$className": "DataModel",',
		`    "Workspace": \{ "$properties": \{ "StreamingEnabled": true{streamingProps(spec)} }{table.concat(
			maps
		)} },`,
		'    "ReplicatedStorage": {',
		'      "Framework": { "$path": "../../packages/framework/src" },',
		'      "Vendor": { "$className": "Folder", "TopbarPlus": { "$path": "../../vendor/TopbarPlus" } },',
		`      "{template:sub(1, 1):upper()}{template:sub(2)}": \{`,
		'        "$className": "Folder",',
		table.concat(shared, "\n"),
		'        "Config": { "$path": "Config.luau" }',
		`      }{table.concat(assets)}`,
		"    },",
		`    "ServerScriptService": \{ "Server": \{ "$path": "{root}/server" } },`,
		`    "StarterPlayer": \{ "StarterPlayerScripts": {players} }{first},`,
		'    "LocalizationService": { "Game": { "$path": "Localization.csv" } },' .. sounds,
		'    "ServerStorage": { "Vendor": { "$className": "Folder", "ProfileStore": { "$path": "../../vendor/ProfileStore.luau" } } }',
		"  }",
		"}",
		"",
	}, "\n")
	-- The promo and comedy briefs guide clips and writing, and the market trace guides the
	-- dashboard; they stay out of the place.
	local config = table.clone(spec)
	config.promo = nil
	config.comedy = nil
	config.market = nil
	-- Badges are earned on their `on` moment `count` times; templates read the default here.
	if spec.badges then
		config.badges = {}
		for i, badge in spec.badges do
			config.badges[i] = table.clone(badge)
			config.badges[i].count = badge.count or 1
		end
	end
	return {
		["Config.luau"] = `-- Generated by tools/factory from {specPath}. Edit the spec, not this file.\n\nreturn {literal(
			config,
			0
		)}\n`,
		["default.project.json"] = project,
		["Localization.csv"] = (Localization.csv(spec)),
	}
end

return Generate
