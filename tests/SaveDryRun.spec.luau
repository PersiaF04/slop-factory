-- Forward-compatibility dry run (#1756): every shipped save fixture loads at the current
-- version, takes a session's changes plus a field only a newer build knows, writes back
-- and reloads without dropping a key — reconcile preserves what it does not recognise, so
-- a rolled-back server never eats forward-written data. A save stamped newer than this
-- build is refused cleanly (SaveSchema is one-way), which is the contract that protects
-- it: it leaves the newer save untouched instead of loading and truncating it.
local SaveSchema = require("../packages/framework/src/SaveSchema")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local FIXTURES = "tests/fixtures/saves"

-- The DataStore serializes every write: decode(encode(x)) is the round-trip a save takes.
local function roundTrip(data: any): any
	return serde.decode("json", serde.encode("json", data))
end

-- First key/value in `old` missing or changed in `new`, or nil (`new` may add keys).
local function kept(old: any, new: any, path: string): string?
	for key, value in old do
		local at = `{path}.{key}`
		if type(value) == "table" and type(new[key]) == "table" then
			local bad = kept(value, new[key], at)
			if bad then
				return bad
			end
		elseif new[key] ~= value and key ~= "_version" then
			return `{at} was {value}, is {new[key]}`
		end
	end
	return nil
end

-- Every key path in `old` exists in `new` (values may differ — sessions change them).
local function present(old: any, new: any, path: string): string?
	for key, value in old do
		local at = `{path}.{key}`
		if type(value) == "table" then
			if type(new[key]) ~= "table" then
				return `{at} missing`
			end
			local bad = present(value, new[key], at)
			if bad then
				return bad
			end
		elseif new[key] == nil then
			return `{at} missing`
		end
	end
	return nil
end

-- The module holding the save schema: Rules, or Meta where Rules is gameplay-only.
local function schemaFor(template: string)
	local module
	for _, name in { "Rules", "Meta" } do
		local path = `templates/{template}/src/shared/{name}.luau`
		if fs.isFile(path) and string.find(fs.readFile(path), "defaults", 1, true) then
			module = name
			break
		end
	end
	assert(module, `{template}: no shared module with save defaults`)
	local config = require(`../templates/{template}/src/shared/Config`)
	local rules = require(`../templates/{template}/src/shared/{module}`)
	return config,
		SaveSchema.new({
			version = config.saveVersion,
			defaults = rules.defaults(config),
			migrations = rules.migrations,
		})
end

-- A session: earn currency, gain a critter, write a field only a newer build knows about.
local function playSession(data: any)
	if type(data.currencies) == "table" then
		local key = next(data.currencies)
		if key and type(data.currencies[key]) == "number" then
			data.currencies[key] += 25
		end
	end
	if type(data.inventory) == "table" then
		data.inventory.dryRun = { id = "dry_run_critter" }
	end
	data.futureFeature = { level = 2, tries = 3 }
end

return function(t)
	for _, template in fs.readDir(FIXTURES) do
		local dir = `{FIXTURES}/{template}`
		local config, schema = schemaFor(template)

		t.test(`{template}: every fixture survives a session and keeps unknown keys`, function()
			for _, file in fs.readDir(dir) do
				local path = `{dir}/{file}`
				local fixture = serde.decode("json", fs.readFile(path))
				local loaded, reason = schema:load(roundTrip(fixture))
				t.expect(loaded ~= nil, `{path}: {reason}`)
				playSession(loaded)
				local written = roundTrip(loaded) -- the DataStore write
				local again, againReason = schema:load(roundTrip(written))
				t.expect(again ~= nil, `{path} reload: {againReason}`)
				local bad = present(fixture, again, "save")
				t.expect(bad == nil, `{path} dropped an original key: {bad}`)
				bad = kept(written, again, "save")
				t.expect(bad == nil, `{path} dropped a written key: {bad}`)
			end
		end)

		t.test(`{template}: a v{config.saveVersion + 1} save is refused, not truncated`, function()
			local path = `{dir}/v{config.saveVersion}.json`
			local future = serde.decode("json", fs.readFile(path))
			future._version = config.saveVersion + 1
			future.futureFeature = { level = 9 }
			local data, reason = schema:load(future)
			t.expect(data == nil, `{path} at v{config.saveVersion + 1} loaded`)
			t.expect(type(reason) == "string" and #reason > 0, "refused without a reason")
			t.expect(future.futureFeature.level == 9, "load ate the newer fields")
		end)
	end
end
