--!strict
-- `factory init <template> <slug>`: a starter games/<slug>/spec.yaml that already validates.
-- Starts from the template's own sample Config (a known-valid loop) and marks every name the
-- owner must invent with TODO; `validate` and `new` report each one as `still a TODO: <path>`.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Captures = require("../trailer/captures")

local Starter = {}

-- Comments written above each top-level field; any other field is the template's loop.
local COMMENTS = {
	name = "The game's title on Roblox: an original name, never another game's.",
	slug = "Folder and project name under games/.",
	template = "The genre template this game is built on.",
	uniqueMechanic = "The one mechanic that sets this game apart from every other game.",
	theme = "Primary and accent colours of the UI.",
	saveVersion = "Bump with a migration when the save layout changes.",
	monetization = "Robux products and passes; ids stay placeholders until they exist on Roblox.",
	comedy = "Clip brief (#205): premise, cast flaws, running gags and funny fails. Kid-safe.",
	promo = "Short-form clip hooks, the moments worth filming and the tone (#205).",
}
local FIRST = { "name", "slug", "template", "uniqueMechanic", "theme", "saveVersion" }

local function todo(text: string): string
	return `TODO {text}`
end

-- Renames every item that has a string id: the sample's names belong to the sample.
local function rename(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = rename(child)
	end
	if type(value.id) == "string" and type(value.name) == "string" then
		copy.name = todo(`name for {value.id}`)
	end
	return copy
end

-- The starter spec as a table: the sample's loop numbers, TODO names and clip stubs.
function Starter.make(template: string, slug: string): any
	local sample = require(`../../templates/{template}/src/shared/Config`) :: any
	local spec = rename(sample)
	spec.name, spec.slug, spec.template = todo("game name"), slug, template
	spec.uniqueMechanic = todo("the one mechanic that sets this game apart")
	spec.theme = spec.theme or { primary = "#ff922b", accent = "#74c0fc" }
	local cast = { who = todo("cast member"), flaw = todo("their flaw") }
	spec.comedy = {
		premise = todo("one silly sentence about the world"),
		cast = table.create(2, cast),
		gags = table.create(5, todo("a running gag")),
		fails = table.create(2, todo("a funny fail")),
	}
	local moment = { kind = "milestone", text = todo("a moment worth filming") }
	spec.promo = {
		tone = "silly",
		hooks = table.create(3, todo("a clip's opening line")),
		moments = table.create(2, moment),
	}
	return spec
end

-- The spec as YAML, one block per top-level field with its comment above it.
function Starter.yaml(spec: any): string
	local keys = {}
	for key in spec do
		table.insert(keys, key)
	end
	-- FIRST fields in order, then the rest alphabetically.
	table.sort(keys, function(a, b)
		local i, j = table.find(FIRST, a) or 99, table.find(FIRST, b) or 99
		return i < j or (i == j and a < b)
	end)
	local out = {
		"# Starter spec by factory init: replace every TODO, then run",
		`#   lune run tools/factory new {spec.template} games/{spec.slug}/spec.yaml`,
	}
	for _, key in keys do
		table.insert(
			out,
			`# {COMMENTS[key] or "Loop numbers from the template's sample: tune them."}`
		)
		table.insert(out, (string.gsub(serde.encode("yaml", { [key] = spec[key] }), "\n$", "")))
	end
	return table.concat(out, "\n") .. "\n"
end

-- Paths of every string that still starts with TODO, sorted.
function Starter.todos(value: any, path: string?): { string }
	local found = {}
	if type(value) == "string" and string.sub(value, 1, 4) == "TODO" then
		table.insert(found, path or "")
	elseif type(value) == "table" then
		for key, child in value do
			local at = if type(key) == "number"
				then `{path or ""}[{key}]`
				else if path then `{path}.{key}` else tostring(key)
			for _, inner in Starter.todos(child, at) do
				table.insert(found, inner)
			end
		end
	end
	table.sort(found)
	return found
end

-- Writes games/<slug>/spec.yaml under `root`, refusing a folder that already exists.
function Starter.write(template: string, slug: string, root: string): (string?, string?)
	local folder = `{root}/{slug}`
	if fs.isDir(folder) then
		return nil, `{folder} already exists: factory init never overwrites a game`
	end
	fs.writeDir(folder)
	fs.writeFile(`{folder}/spec.yaml`, Starter.yaml(Starter.make(template, slug)))
	Captures.ensure(slug, root)
	return `{folder}/spec.yaml`, nil
end

return Starter
