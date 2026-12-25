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

	t.test(
		"three named variants: as planned, next hook with swapped colours, payoff frame",
		function()
			local spec = {
				slug = "k",
				name = "K",
				theme = { primary = "#111111", accent = "#222222" },
				promo = {
					hooks = { "Hook one", "Hook two", "Hook three" },
					moments = {
						{ kind = "hatch", text = "a hatch" },
						{ kind = "milestone", text = "a milestone" },
					},
				},
			}
			local clip = Clips.build(spec)[1]
			local a, b, c = table.unpack(Clips.variants(spec, clip, 1))
			t.expect(
				a.id == "k-1-hook-payoff-a"
					and b.id == "k-1-hook-payoff-b"
					and c.id == "k-1-hook-payoff-c"
			)
			t.expect(a.plan.shots[1].text == "Hook one" and a.plan.colors.primary == "#111111")
			t.expect(b.plan.shots[1].text == "Hook two" and b.plan.colors.primary == "#222222")
			t.expect(
				c.plan.shots[1].text == "Hook three"
					and c.plan.shots[1].clip == "moment-1"
					and c.plan.shots[1].start == 2
			)
			t.expect(
				clip.plan.shots[1].text == "Hook one" and clip.plan.colors.primary == "#111111",
				"base clip untouched"
			)
		end
	)

	t.test(
		"comic timing: payoffs punch, reveals pause first, cuts scratch, showcases freeze",
		function()
			local spec = {
				slug = "k",
				name = "K",
				promo = {
					hooks = { "Hook one", "Hook two", "Hook three" },
					moments = {
						{ kind = "hatch", text = "a hatch" },
						{ kind = "milestone", text = "a milestone" },
					},
				},
			}
			local beats = {}
			for _, clip in Clips.build(spec) do
				local shots = clip.plan.shots
				beats[clip.format] = `{shots[1].beat or "-"}/{shots[2].beat or "-"}`
			end
			t.expect(beats["hook-payoff"] == "-/zoom-punch", beats["hook-payoff"])
			t.expect(beats.reveal == "silence/zoom-punch" and beats["before-after"] == "-/scratch")
			t.expect(
				beats["rate-my"] == "freeze/-" and beats.challenge == "silence/freeze",
				beats.challenge
			)
		end
	)

	t.test("anime games add a slow-mo power-up, a rival arc and rate my pull", function()
		local spec = {
			slug = "a",
			name = "A",
			style = "anime",
			comedy = { cast = { { who = "Hero" }, { who = "Captain Crumb" } } },
			promo = {
				hooks = { "Hook one", "Hook two", "Hook three" },
				moments = { { kind = "rare-pull", text = "a rare pull" } },
			},
		}
		local formats, byFormat = {}, {}
		for _, clip in Clips.build(spec) do
			table.insert(formats, clip.format)
			byFormat[clip.format] = clip.plan.shots
		end
		t.expect(
			byFormat["power-up"][2].beat == "slow-mo"
				and byFormat["power-up"][2].text == "a rare pull"
		)
		t.expect(byFormat["power-up"][2].cue == nil, "only a transform moment is cued")
		t.expect(byFormat["rival-arc"][1].text == "Captain Crumb wants a rematch")
		t.expect(byFormat["rate-my-pull"] ~= nil, table.concat(formats, ","))
		spec.style = nil
		for _, clip in Clips.build(spec) do
			t.expect(
				clip.format ~= "power-up" and clip.format ~= "rival-arc",
				"classic games skip them"
			)
		end
	end)

	t.test("a transform moment is the power-up payoff, cued to the real burst", function()
		local spec = {
			slug = "f",
			name = "F",
			style = "anime",
			promo = {
				hooks = { "Hook one", "Hook two", "Hook three" },
				moments = {
					{ kind = "rare-pull", text = "a rare pull" },
					{ kind = "transform", text = "the first full form" },
				},
			},
		}
		for _, clip in Clips.build(spec) do
			if clip.format == "power-up" then
				local shot = clip.plan.shots[2]
				t.expect(shot.text == "the first full form" and shot.cue == "transform")
			end
		end
	end)

	t.test("a capture timeline starts each moment shot 1 s before its real moment", function()
		local spec = {
			slug = "k",
			name = "K",
			promo = {
				hooks = { "Hook one", "Hook two", "Hook three" },
				moments = {
					{ kind = "hatch", text = "a hatch" },
					{ kind = "milestone", text = "a milestone" },
				},
			},
		}
		local clips = Clips.build(spec)
		local timeline = { { t = 0.5, kind = "hatch" }, { t = 12, kind = "hatch" } }
		local cued = Clips.cue(clips[1], timeline)
		t.expect(
			cued.plan.shots[2].cue == "hatch" and cued.plan.shots[2].start == 0,
			"clamped at 0"
		)
		t.expect(Clips.cue(clips[3], { { t = 12, kind = "hatch" } }).plan.shots[2].start == 11)
		t.expect(Clips.cue(clips[2], timeline).plan.shots[2].start == nil, "no milestone captured")
		t.expect(clips[1].plan.shots[2].start == nil, "base clip untouched")
	end)
end
