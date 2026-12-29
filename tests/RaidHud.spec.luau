-- The Patchwork raid HUD's pure rules (#1189): health, phases, clock, party rows, end card.
local RaidHud = require("../templates/simulator/src/shared/RaidHud")

local function fmt(n: number): string
	return tostring(n)
end

return function(t)
	t.test("health is the share of shields up, 0 with none", function()
		t.expect(RaidHud.health({ shields = 3, total = 6 }) == 0.5)
		t.expect(RaidHud.health({ shields = 0, total = 0 }) == 0 and RaidHud.health(nil) == 0)
		t.expect(RaidHud.health({ shields = 9, total = 6 }) == 1, "clamped")
	end)
	t.test("three phases with a marker at each seam", function()
		local m = RaidHud.markers()
		t.expect(#m == 2 and m[1] == 2 / 3 and m[2] == 1 / 3)
		t.expect(RaidHud.phase(1) == 1 and RaidHud.phase(0.7) == 1)
		t.expect(RaidHud.phase(0.5) == 2 and RaidHud.phase(0.2) == 3 and RaidHud.phase(0) == 3)
	end)
	t.test("the clock reads m:ss and turns urgent in the last 30 s", function()
		local text, urgent = RaidHud.clock(179)
		t.expect(text == "2:59" and not urgent)
		text, urgent = RaidHud.clock(30)
		t.expect(text == "0:30" and urgent)
		t.expect(RaidHud.clock(-4) == "0:00" and RaidHud.clock(nil) == "0:00")
	end)
	t.test("hits count shields broken in the same raid only", function()
		t.expect(RaidHud.hits({ shields = 5, total = 7 }, { shields = 3, total = 7 }) == 2)
		t.expect(RaidHud.hits({ shields = 1, total = 7 }, { shields = 9, total = 9 }) == 0)
		t.expect(RaidHud.hits(nil, { shields = 3, total = 7 }) == 0)
	end)
	t.test("party rows: the top four, or the top three and you", function()
		local top = {}
		for i = 1, 4 do
			top[i] = { name = `p{i}`, taps = 50 - i }
		end
		local rows = RaidHud.party(top, { rank = 2, taps = 48 })
		t.expect(#rows == 4 and rows[2].me and rows[2].name == RaidHud.TEXT.you)
		t.expect(rows[1].name == "p1" and not rows[1].me and rows[4].rank == 4)
		rows = RaidHud.party(top, { rank = 9, taps = 3 })
		t.expect(#rows == 4 and rows[3].name == "p3" and rows[4].me and rows[4].rank == 9)
		t.expect(#RaidHud.party(nil, nil) == 0 and #RaidHud.party(top, nil) == 4)
	end)
	t.test("the end card's share, stars, best and time", function()
		t.expect(RaidHud.share(50, 5, 40) == 0.25 and RaidHud.share(9, 0, 40) == 0)
		t.expect(RaidHud.stars(true, 0.09) == 1 and RaidHud.stars(true, 0.1) == 2)
		t.expect(RaidHud.stars(true, 0.25) == 3 and RaidHud.stars(false, 1) == 0)
		local best, fresh = RaidHud.best(50, 50)
		t.expect(best == 50 and not fresh, "a tie is not a new best")
		t.expect(RaidHud.took({ phase = "on", left = 78 }, 180) == 102)
		t.expect(RaidHud.took({ phase = "off", left = 3000 }, 180) == 180, "a loss ran it out")
	end)
	t.test("the end card: won, lost, or not joined; nil while the raid runs", function()
		t.expect(RaidHud.card({ phase = "on" }, 2500, fmt) == nil)
		local won = RaidHud.card({ result = "won", me = { rank = 1, taps = 9 } }, 2500, fmt) :: any
		t.expect(won.title == RaidHud.TEXT.won and won.body == "+2500 Static" and won.tone == "buy")
		local lost = RaidHud.card(
			{ result = "lost", shields = 2, me = { rank = 1, taps = 9 } },
			1,
			fmt
		) :: any
		t.expect(lost.tone == "close" and lost.body == "2 shields left")
		local away = RaidHud.card({ result = "won" }, 2500, fmt) :: any
		t.expect(away.body == RaidHud.TEXT.joinBody)
	end)
	t.test(
		"the MVP rows word each phase's measure; a practice raid pays PRACTICE.reward",
		function()
			local Phases = require("../templates/simulator/src/shared/RaidPhases")
			local rows = RaidHud.mvps({
				mvps = {
					shields = { name = "Ann", stat = 212 },
					gears = { name = "Bo", stat = 9 },
					core = { name = "Cy", stat = 640, me = true },
				},
			}, Phases)
			t.expect(
				#rows == 3 and rows[1].phase == "shields" and rows[3].me,
				"phase order, your flag"
			)
			t.expect(
				rows[1].stat == "212 taps"
					and rows[2].stat == "9 cores"
					and rows[3].stat == "640 damage",
				"each measure worded, number first"
			)
			t.expect(#RaidHud.mvps({ mvps = {} }, Phases) == 0, "no MVPs, no rows")
			local won = RaidHud.card(
				{ result = "won", me = { rank = 1, taps = 9 }, practice = true },
				2500,
				fmt,
				Phases
			) :: any
			t.expect(won.practice and won.body == "+625 Static", "a quarter of the win")
		end
	)
end
