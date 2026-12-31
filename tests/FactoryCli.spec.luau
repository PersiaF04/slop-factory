local Cli = require("../tools/factory/cli")
local Generate = require("../tools/factory/generate")
local Spec = require("../tools/factory/spec")
local Starter = require("../tools/factory/starter")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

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

	t.test(
		"spec sound ids become SoundService sfx_ attributes, sorted, as whole numbers",
		function()
			local spec = {
				slug = "demo",
				name = "Demo",
				assets = { sfx = { hatch = 84513335022141, buy = 7 } },
			}
			local project =
				Generate.files("simulator", spec, "games/demo/spec.yaml")["default.project.json"]
			t.expect(
				string.find(
					project,
					'"SoundService": { "$attributes": { "sfx_buy": 7, "sfx_hatch": 84513335022141 } },',
					1,
					true
				)
			)
			local bare = Generate.files(
				"simulator",
				{ slug = "demo", name = "Demo" },
				"games/demo/spec.yaml"
			)
			t.expect(
				not string.find(bare["default.project.json"], "SoundService", 1, true),
				"no ids, no node"
			)
		end
	)

	t.test(
		"the ReplicatedFirst script carries the title, and the paperCloud id once uploaded",
		function()
			-- The title is new (the loader showed "Game": game.Name on a client); the cloud id
			-- still rides only once uploaded, so 0 or no assets leaves it out.
			local function project(assets, name)
				local spec = { slug = "demo", name = name or "Demo", assets = assets }
				return Generate.files("simulator", spec, "games/demo/spec.yaml")["default.project.json"]
			end
			local first = '"First": { "$path": "../../templates/simulator/src/first"'
			t.expect(
				string.find(
					project({ paperCloud = 98765432101 }),
					first .. ', "$attributes": { "title": "Demo", "paperCloud": 98765432101 } }',
					1,
					true
				)
			)
			local bare = first .. ', "$attributes": { "title": "Demo" } }'
			t.expect(string.find(project({ paperCloud = 0 }), bare, 1, true), "0 is no cloud")
			t.expect(string.find(project(nil), bare, 1, true), "no assets, no cloud")
			t.expect(
				string.find(project(nil, 'Say "Hi"'), '"title": "Say Hi"', 1, true),
				"quotes can't break the JSON"
			)
			local both = project({ paperCloud = 98765432101, paperPanel = 12345678901 })
			t.expect(
				string.find(both, '"paperPanel": 12345678901', 1, true) ~= nil,
				"the HUD paper art id reaches the loader"
			)
		end
	)

	t.test("a game's map/*.rbxm joins Workspace in the generated project", function()
		local project = Generate.files(
			"simulator",
			{ slug = "kite-rush", name = "Kite Rush" },
			"games/kite-rush/spec.yaml"
		)["default.project.json"]
		t.expect(
			string.find(project, '"KiteRushMap": { "$path": "map/KiteRushMap.rbxm" }', 1, true),
			project
		)
		local bare =
			Generate.files("simulator", { slug = "demo", name = "Demo" }, "games/demo/spec.yaml")
		t.expect(
			not string.find(bare["default.project.json"], ".rbxm", 1, true),
			"no map folder, no map"
		)
	end)

	t.test("init takes a template and a lowercase slug", function()
		local cmd = Cli.parse({ "init", "grow", "moss-patch" })
		t.expect(cmd ~= nil and cmd.template == "grow" and cmd.spec == "moss-patch")
		t.expect(
			Cli.parse({ "init", "grow" }) == nil
				and Cli.parse({ "init", "grow", "Moss Patch" }) == nil
		)
	end)

	t.test("every template's starter validates, with each invented name a TODO", function()
		for _, template in fs.readDir("templates") do
			local text = Starter.yaml(Starter.make(template, "starter-demo"))
			local spec, errors = Spec.parse(text, template)
			t.expect(spec ~= nil, `{template}: {table.concat(errors or {}, "; ")}`)
			local todos = Starter.todos(serde.decode("yaml", text))
			for _, path in { "name", "uniqueMechanic", "comedy.premise", "promo.hooks[1]" } do
				t.expect(table.find(todos, path) ~= nil, `{template}: {path} is not a TODO`)
			end
			t.expect(
				string.find(text, "\n# The one mechanic that sets this game apart", 1, true) ~= nil
			)
		end
		local collector = Starter.todos(Starter.make("collector", "starter-demo"))
		t.expect(table.find(collector, "collection.collectibles[1].name") ~= nil)
	end)

	t.test("no sample game still has a TODO, and init never overwrites a game", function()
		for _, slug in fs.readDir("games") do
			local path = `games/{slug}/spec.yaml`
			if fs.isFile(path) then
				local todos = Starter.todos(serde.decode("yaml", fs.readFile(path)))
				t.expect(#todos == 0, `{slug}: still a TODO: {todos[1]}`)
			end
		end
		local written, problem = Starter.write("collector", "goofball-heist", "games")
		t.expect(written == nil and string.find(problem or "", "already exists", 1, true) ~= nil)
		local root = "build/test-starter-captures"
		local spec = Starter.write("collector", "starter-demo", root)
		local readme = fs.isFile(`{root}/starter-demo/captures/README.md`)
		fs.removeDir(root)
		t.expect(spec ~= nil and readme, "init gives the new game its captures README")
	end)
end
