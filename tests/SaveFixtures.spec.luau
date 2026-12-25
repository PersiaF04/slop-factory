-- Save-safety gate (#155): every template that saves keeps one real-shaped old save per
-- schema version in tests/fixtures/saves/<template>/v<N>.json. Fixtures are append-only:
-- each must migrate to the current version with no stale or wrong-typed fields, and the
-- newest must match today's defaults, so a schema change without a migration fails here.
local SaveSchema = require("../packages/framework/src/SaveSchema")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function rules(template: string, file: string?)
	return {
		config = require(`../templates/{template}/src/shared/Config`),
		rules = require(`../templates/{template}/src/shared/{file or "Rules"}`),
	}
end

local SAVING = {
	collector = rules("collector"),
	defense = rules("defense", "Meta"),
	fighter = rules("fighter"),
	grow = rules("grow"),
	obby = rules("obby"),
	raise = rules("raise"),
	rng = rules("rng"),
	rpg = rules("rpg"),
	simulator = rules("simulator"),
	tame = rules("tame"),
	tycoon = rules("tycoon"),
}

-- Compares `data` against `defaults`: every default key present with the same type
-- (recursing into non-empty default tables) and, at the top level, no keys the defaults
-- do not know (stale fields). Nested tables may be maps keyed by item ids, so extra keys
-- there are allowed.
local function check(data: any, defaults: any, path: string): string?
	for key, default in defaults do
		if typeof(data[key]) ~= typeof(default) then
			return `{path}.{key} is {typeof(data[key])}, defaults say {typeof(default)}`
		end
		if type(default) == "table" and next(default) ~= nil then
			local problem = check(data[key], default, `{path}.{key}`)
			if problem then
				return problem
			end
		end
	end
	for key in if path == "save" then data else {} do
		if defaults[key] == nil and key ~= "_version" then
			return `{path}.{key} is not in the defaults (missing migration?)`
		end
	end
	return nil
end

return function(t)
	t.test("every saving template is covered by the gate", function()
		for _, template in fs.readDir("templates") do
			local server = `templates/{template}/src/server/init.server.luau`
			if
				fs.isFile(server) and string.find(fs.readFile(server), "SaveSchema.new", 1, true)
			then
				t.expect(SAVING[template], `{template} saves but is not in SaveFixtures.SAVING`)
			end
		end
	end)

	for template, entry in SAVING do
		local defaults = entry.rules.defaults(entry.config)
		local version = entry.config.saveVersion
		local schema = SaveSchema.new({
			version = version,
			defaults = defaults,
			migrations = entry.rules.migrations,
		})

		t.test(`{template}: a fixture for every save version migrates cleanly`, function()
			for v = 1, version do
				local path = `tests/fixtures/saves/{template}/v{v}.json`
				t.expect(fs.isFile(path), `{path} missing: add an old save for v{v}`)
				local fixture = serde.decode("json", fs.readFile(path))
				t.expect((fixture._version or 1) == v, `{path} must hold a v{v} save`)
				local data, reason = schema:load(fixture)
				t.expect(data, reason)
				local problem = check(data, defaults, "save")
				t.expect(problem == nil, `{path}: {problem}`)
			end
		end)

		t.test(`{template}: the newest fixture matches today's defaults`, function()
			local path = `tests/fixtures/saves/{template}/v{version}.json`
			local fixture = serde.decode("json", fs.readFile(path))
			for key in defaults do
				t.expect(
					fixture[key] ~= nil,
					`{path} lacks {key}: bump saveVersion and add a fixture`
				)
			end
			t.expect(check(fixture, defaults, "save") == nil, `{path} differs from the defaults`)
		end)
	end

	t.test("the gate catches a rename without a migration", function()
		local defaults = { coins = 0 }
		local data = SaveSchema.new({ version = 1, defaults = defaults }):load({ money = 5 })
		t.expect(check(data, defaults, "save") ~= nil)
		t.expect(check({ coins = "5" }, defaults, "save") ~= nil, "wrong type caught")
	end)
end
