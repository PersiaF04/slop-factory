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
	t.test(
		"the footage check lists found and missing slots and exits 1 unless allow-missing",
		function()
			local args = {
				"run",
				"tools/trailer/footage",
				"games/kite-rush/spec.yaml",
				"tests/fixtures/captures",
			}
			local strict = process.spawn("lune", args)
			t.expect(not strict.ok, "exits 1 with slots missing")
			t.expect(
				string.find(
					strict.stdout,
					"found    peak  tests/fixtures/captures/kite-rush/captures/peak.mp4",
					1,
					true
				) ~= nil,
				strict.stdout
			)
			t.expect(
				string.find(strict.stdout, "missing  hook-1", 1, true) ~= nil,
				"names a missing trailer slot"
			)
			t.expect(
				string.find(strict.stdout, "missing  reveal", 1, true) ~= nil,
				"names a missing series slot"
			)
			table.insert(args, "allow-missing")
			t.expect(process.spawn("lune", args).ok, "allow-missing only reports")
			-- Every slot present: the check passes without the flag.
			local root = "build/test-footage"
			fs.writeDir(`{root}/kite-rush/captures`)
			for line in string.gmatch(strict.stdout, "[^\n]+") do
				local slot = string.match(line, "^%a+%s+(%S+)%s+%S+%.mp4$")
				if slot then
					fs.writeFile(`{root}/kite-rush/captures/{slot}.mp4`, "")
				end
			end
			local full = process.spawn(
				"lune",
				{ "run", "tools/trailer/footage", "games/kite-rush/spec.yaml", root }
			)
			fs.removeDir(root)
			t.expect(
				full.ok and string.find(full.stdout, "all footage found", 1, true) ~= nil,
				full.stdout
			)
		end
	)
end
