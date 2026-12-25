local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Captures = require("../tools/trailer/captures")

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
		t.expect(
			string.find(result.stdout, "no footage for", 1, true) ~= nil,
			"names missing slots"
		)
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
	t.test("found captures are copied once and mapped into every plan's clips", function()
		local public = "build/test-captures-public"
		local plans = {
			{ shots = { { clip = "peak" }, { clip = "hook-1" }, { kind = "cta" } } },
			{ shots = { { clip = "peak" } } },
		}
		t.expect(Captures.path("kite-rush", "peak") == "games/kite-rush/captures/peak.mp4")
		local missing = Captures.attach(plans, "kite-rush", "tests/fixtures/captures", public)
		local copied = fs.isFile(`{public}/kite-rush-peak.mp4`)
		fs.removeDir(public)
		t.expect(#missing == 1 and missing[1] == "hook-1", table.concat(missing, ","))
		t.expect(copied, "peak footage copied into public/")
		t.expect(plans[1].clips.peak == "kite-rush-peak.mp4" and plans[2].clips.peak ~= nil)
		t.expect(plans[1].clips["hook-1"] == nil, "a missing slot keeps the gradient")
	end)
	t.test("footage is git-ignored except each game's captures README", function()
		local function ignored(path: string): boolean
			return process.spawn("git", { "check-ignore", "-q", "--no-index", path }).ok
		end
		t.expect(ignored("games/kite-rush/captures/peak.mp4"), "footage must stay out of git")
		t.expect(ignored("games/kite-rush/captures/take-2.mov"), "any capture file is ignored")
		t.expect(not ignored("games/kite-rush/captures/README.md"), "the README is tracked")
		t.expect(
			not ignored("tests/fixtures/captures/kite-rush/captures/peak.mp4"),
			"fixtures stay"
		)
		for _, slug in fs.readDir("games") do
			if fs.isDir(`games/{slug}`) then
				local readme = `games/{slug}/captures/README.md`
				t.expect(
					fs.isFile(readme) and fs.readFile(readme) == Captures.README,
					`{readme} is stale`
				)
			end
		end
	end)

	t.test("ensure writes a captures README once and keeps the owner's edits", function()
		local root = "build/test-captures-ensure"
		local folder = Captures.ensure("demo", root)
		local written = fs.readFile(`{folder}/README.md`)
		fs.writeFile(`{folder}/README.md`, "mine")
		Captures.ensure("demo", root)
		local kept = fs.readFile(`{folder}/README.md`)
		fs.removeDir(root)
		t.expect(folder == `{root}/demo/captures` and written == Captures.README, folder)
		t.expect(kept == "mine", "ensure never overwrites")
	end)

	t.test("the footage CLI lists every slot and fails while any is missing", function()
		local args = { "run", "tools/trailer/footage", "games/kite-rush/spec.yaml" }
		local strict = process.spawn("lune", args)
		local line = "missing games/kite-rush/captures/peak.mp4"
		t.expect(not strict.ok and string.find(strict.stdout, line, 1, true), strict.stdout)
		t.expect(string.find(strict.stdout, "moment-1.mp4", 1, true), "series slots listed")
		table.insert(args, "allow-missing")
		local relaxed = process.spawn("lune", args)
		t.expect(relaxed.ok, relaxed.stdout .. relaxed.stderr)
	end)
end
