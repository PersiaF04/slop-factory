local Cli = require("../tools/factory/cli")
local Generate = require("../tools/factory/generate")

return function(t)
	t.test("accepts new and validate with a template and a yaml spec", function()
		local cmd = Cli.parse({ "new", "simulator", "games/demo/spec.yaml" })
		t.expect(cmd ~= nil and cmd.name == "new" and cmd.template == "simulator")
		t.expect(
			cmd.spec == "games/demo/spec.yaml"
				and Cli.parse({ "validate", "obby", "spec.yml" }) ~= nil
		)
	end)

	t.test("rejects unknown commands and missing arguments", function()
		local cmd, err = Cli.parse({ "deploy", "simulator", "spec.yaml" })
		t.expect(cmd == nil and err == Cli.USAGE)
		t.expect(Cli.parse({ "new" }) == nil and Cli.parse({ "new", "simulator" }) == nil)
		t.expect(Cli.parse({ "new", "simulator", "spec.json" }) == nil)
	end)

	t.test("ideas takes a trends file and an optional report", function()
		local cmd = Cli.parse({ "ideas", "notes/trends.yaml", "build/analytics.json" })
		t.expect(
			cmd ~= nil and cmd.spec == "notes/trends.yaml" and cmd.report == "build/analytics.json"
		)
		t.expect(Cli.parse({ "ideas", "trends.yaml" }) ~= nil and Cli.parse({ "ideas" }) == nil)
	end)

	t.test("Luau literals are deterministic and readable", function()
		t.expect(
			Generate.literal({ b = 2.5, a = 'x"y', c = true }, 0)
				== '{ a = "x\\"y", b = 2.5, c = true }'
		)
		t.expect(
			Generate.literal({ list = { { id = 1 } } }, 0)
				== "{\n\tlist = {\n\t\t{ id = 1 },\n\t},\n}"
		)
		t.expect(Generate.literal({}, 0) == "{}" and Generate.literal(true, 0) == "true")
		local long = Generate.literal({ text = string.rep("x", 120) }, 0)
		t.expect(string.find(long, "\n", 1, true) ~= nil, "long tables wrap")
		-- A long key pushes a flat table past 100 columns: it must wrap, or stylua rejects it.
		local inner = { a = string.rep("x", 65), b = 1 } -- `{ a = "xx...", b = 1 }` is 82 wide
		local keyed = Generate.literal({ list = { { transformation = inner } } }, 0)
		for line in string.gmatch(keyed, "[^\n]+") do
			local _, tabs = string.gsub(line, "\t", "")
			t.expect(#line + 3 * tabs <= 100, `line over 100 columns: {line}`)
		end
	end)

	t.test("generated project swaps in the game's Config and reuses template code", function()
		local files =
			Generate.files("simulator", { slug = "demo", name = "Demo" }, "games/demo/spec.yaml")
		local project = files["default.project.json"]
		t.expect(string.find(project, '"Config": { "$path": "Config.luau" }', 1, true))
		t.expect(string.find(project, "templates/simulator/src/shared/Rules.luau", 1, true))
		t.expect(
			not string.find(project, "shared/Config.luau", 1, true),
			"template sample config not used"
		)
		t.expect(
			string.find(files["Config.luau"], 'slug = "demo"', 1, true)
				and files["Config.luau"]:find("saveVersion = 1")
		)
	end)
end
