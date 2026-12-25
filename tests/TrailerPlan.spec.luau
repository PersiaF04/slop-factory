local Contrast = require("../packages/framework/src/Contrast")
local Plan = require("../tools/trailer/plan")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(t)
	t.test("every sample game plans a 9:16 trailer of 15-30 s with back-to-back shots", function()
		for _, dir in fs.readDir("games") do
			if not fs.isFile(`games/{dir}/spec.yaml`) then
				continue -- e.g. games/_drafts
			end
			local spec = serde.decode("yaml", fs.readFile(`games/{dir}/spec.yaml`))
			local plan = Plan.build(spec)
			local seconds = plan.durationInFrames / plan.fps
			t.expect(seconds >= 15 and seconds <= 30, `{dir}: {seconds} s`)
			t.expect(plan.width == 1080 and plan.height == 1920)
			local next = 0
			for _, shot in plan.shots do
				t.expect(shot.from == next, `{dir}: gap before {shot.kind}`)
				next += shot.frames
			end
			t.expect(next == plan.durationInFrames)
		end
	end)

	t.test("opens on the title, ends on the call to action, uses the spec's colours", function()
		local plan = Plan.build({
			template = "obby",
			name = "Lantern Climb",
			theme = { primary = "#845ef7", accent = "#ffa94d" },
		})
		t.expect(plan.shots[1].kind == "title" and plan.shots[1].text == "Lantern Climb")
		t.expect(plan.shots[#plan.shots].text == "Play Lantern Climb on Roblox")
		t.expect(plan.colors.primary == "#845ef7" and plan.colors.accent == "#ffa94d")
		t.expect(plan.shots[2].kind == "hook" and plan.shots[2].clip == "hook-1")
	end)

	t.test("opens on the peak capture and burns the exact title in as a search line", function()
		local plan = Plan.build({ template = "tycoon", name = "Moss & Gears: Deluxe" })
		t.expect(plan.shots[1].clip == "peak" and plan.shots[1].from == 0)
		t.expect(plan.search == 'Search "Moss & Gears: Deluxe" on Roblox', plan.search)
		local tsx = fs.readFile("tools/trailer/src/Trailer.tsx")
		t.expect(string.find(tsx, "{plan.search}", 1, true), "Trailer.tsx never draws plan.search")
	end)

	t.test("casts the three rarest collectibles, rarest first", function()
		local items = {}
		for _, name in { "Puff", "Leaf", "Moth", "Ray" } do
			table.insert(items, { name = name })
		end
		local plan =
			Plan.build({ template = "simulator", name = "K", collection = { items = items } })
		local shot = plan.shots[#plan.shots - 1]
		t.expect(shot.kind == "cast" and shot.text == "Ray · Moth · Leaf", shot.text)
	end)

	t.test("an unknown template still gets three generic hooks", function()
		local plan = Plan.build({ template = "future", name = "X" })
		t.expect(#plan.shots == 5 and plan.shots[2].text == "Play with friends")
	end)

	t.test("captions are readable: text on its plate clears 4.5:1", function()
		local plan = Plan.build({ template = "obby", name = "Lantern Climb" })
		t.expect(Contrast.ratio(plan.captions.color, plan.captions.background) >= Contrast.MIN_TEXT)
	end)
end
