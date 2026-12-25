local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

return function(t)
	t.test("the series CLI writes three variants per clip and an index", function()
		local dir = "build/test-series"
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/series", "games/kite-rush/spec.yaml", dir }
		)
		t.expect(result.ok, result.stdout .. result.stderr)
		local index = serde.decode("json", fs.readFile(`{dir}/index.json`))
		t.expect(#index >= 15 and #index % 3 == 0, `{#index} clip variants`)
		t.expect(
			string.match(index[1].id, "%-a$") and string.match(index[3].id, "%-c$"),
			index[1].id
		)
		for _, entry in index do
			local plan = serde.decode("json", fs.readFile(`{dir}/{entry.id}.json`))
			t.expect(plan.width == 1080 and plan.search == 'Search "Kite Rush" on Roblox', entry.id)
		end
		fs.writeFile(`{dir}/timeline.json`, serde.encode("json", { { t = 7, kind = "hatch" } }))
		local cued = process.spawn("lune", {
			"run",
			"tools/trailer/series",
			"games/kite-rush/spec.yaml",
			dir,
			`{dir}/timeline.json`,
		})
		local reveal = serde.decode("json", fs.readFile(`{dir}/kite-rush-3-reveal-a.json`))
		fs.removeDir(dir)
		t.expect(cued.ok and reveal.shots[2].start == 6, cued.stdout .. cued.stderr)
	end)

	t.test("the series CLI refuses a spec without a promo brief", function()
		local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		spec.promo = nil
		fs.writeDir("build")
		fs.writeFile("build/no-promo.yaml", serde.encode("yaml", spec))
		local result = process.spawn(
			"lune",
			{ "run", "tools/trailer/series", "build/no-promo.yaml", "build/x" }
		)
		t.expect(
			not result.ok and string.find(result.stdout, "promo: is required", 1, true),
			result.stdout
		)
		fs.removeFile("build/no-promo.yaml")
	end)

	t.test("caption safe zones cover TikTok, Reels and Shorts and leave room for text", function()
		local zones = serde.decode("json", fs.readFile("tools/trailer/src/safe.json"))
		local union = { top = 0, bottom = 0, left = 0, right = 0 }
		for _, platform in { "tiktok", "reels", "shorts" } do
			for side in union do
				union[side] = math.max(union[side], zones[platform][side])
			end
		end
		t.expect(1080 - union.left - union.right >= 800, "safe area too narrow")
		t.expect(1920 - union.top - union.bottom >= 1100, "safe area too short")
	end)
end
