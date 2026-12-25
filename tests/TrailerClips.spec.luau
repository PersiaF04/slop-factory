local Clips = require("../tools/trailer/clips")
local Spec = require("../tools/factory/spec")
local fs = require("@lune/fs")

return function(t)
	t.test("every sample game gets 5-10 vertical clips of 6-15 s with unique ids", function()
		for _, slug in fs.readDir("games") do
			local text = fs.readFile(`games/{slug}/spec.yaml`)
			local spec =
				assert(Spec.parse(text, string.match(text, "\ntemplate:%s*([%w_]+)") :: string))
			local clips = Clips.build(spec)
			t.expect(#clips >= 5 and #clips <= 10, `{slug}: {#clips} clips`)
			local ids = {}
			for _, clip in clips do
				local plan = clip.plan
				local seconds = plan.durationInFrames / plan.fps
				t.expect(seconds >= 6 and seconds <= 15, `{clip.id}: {seconds} s`)
				t.expect(plan.width == 1080 and plan.height == 1920 and not ids[clip.id])
				ids[clip.id] = true
				local last = plan.shots[#plan.shots]
				t.expect(last.kind == "cta" and last.from + last.frames == plan.durationInFrames)
			end
		end
	end)

	t.test("hooks open the moments in order, and reveals use a reveal moment", function()
		local spec = {
			slug = "k",
			name = "Kite Rush",
			promo = {
				tone = "hype",
				hooks = { "Hook one", "Hook two", "Hook three" },
				moments = {
					{ kind = "rebirth", text = "first rebirth" },
					{ kind = "hatch", text = "a legendary hatches" },
				},
			},
		}
		local clips = Clips.build(spec)
		t.expect(clips[1].id == "k-1-hook-payoff" and clips[1].plan.shots[1].text == "Hook one")
		t.expect(
			clips[2].plan.shots[1].text == "Hook two"
				and clips[2].plan.shots[2].text == "a legendary hatches"
		)
		t.expect(
			clips[3].format == "reveal" and clips[3].plan.shots[2].text == "a legendary hatches"
		)
		local formats = {}
		for _, clip in clips do
			table.insert(formats, clip.format)
		end
		t.expect(
			table.concat(formats, ",")
				== "hook-payoff,hook-payoff,reveal,before-after,rate-my,challenge"
		)
		t.expect(
			clips[6].plan.shots[2].text == "a legendary hatches",
			"challenge falls back to the last moment"
		)
	end)

	t.test("never more than ten clips", function()
		local moments = {}
		for i = 1, 12 do
			table.insert(moments, { kind = "milestone", text = `moment {i}` })
		end
		local spec =
			{ slug = "x", name = "X", promo = { hooks = { "a", "b", "c" }, moments = moments } }
		t.expect(#Clips.build(spec) == 10)
	end)
end
