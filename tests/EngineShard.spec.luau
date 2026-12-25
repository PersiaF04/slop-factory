local fs = require("@lune/fs")
local Shard = require("./engine/EngineTests/Shard")

-- Shards must cover every engine suite exactly once, and the Jest pattern must match only them.
return function(t)
	t.test("every suite runs in exactly one shard", function()
		local names = { "Saves", "Economy", "Text", "Economy", "Remote", "Trades", "Odds" }
		local seen = {}
		for shard = 1, 3 do
			for _, name in Shard.pick(names, shard, 3) do
				t.expect(not seen[name], `{name} ran twice`)
				seen[name] = shard
			end
		end
		for _, name in names do
			t.expect(seen[name] ~= nil, `{name} never ran`)
		end
		t.expect(table.concat(Shard.pick(names, 1, 3), ",") == "Economy,Saves")
		t.expect(#Shard.pick(names, 1, 10) == 1 and #Shard.pick(names, 10, 10) == 0)
	end)

	t.test("pattern names whole suites and escapes regex characters", function()
		t.expect(Shard.pattern({ "Economy", "Text" }) == "/(Economy|Text)\\.spec$")
		t.expect(Shard.pattern({ "a.b", "c-d" }) == "/(a\\.b|c\\-d)\\.spec$")
	end)

	t.test("only the engine test place enables loadstring", function()
		local projects = { "default.project.json" }
		for _, root in { "templates", "games" } do
			for _, name in fs.readDir(root) do
				local path = `{root}/{name}/default.project.json`
				if fs.isFile(path) then
					table.insert(projects, path)
				end
			end
		end
		t.expect(#projects > 3, "expected template and game projects")
		for _, path in projects do
			t.expect(
				not string.find(fs.readFile(path), "LoadStringEnabled"),
				`{path} enables loadstring`
			)
		end
		t.expect(
			string.find(
				fs.readFile("tests/engine/default.project.json"),
				'"LoadStringEnabled": true'
			)
		)
	end)
end
