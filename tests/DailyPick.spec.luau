-- DailyPick (#1756 U-DAILY): deterministic daily Atlas level, race track, reset clock & best line.
local DailyPick = require("../templates/simulator/src/shared/DailyPick")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

return function(t)
	t.test("same day key gives same Atlas level and race track; ISO and unix day match", function()
		local a, b = DailyPick.pick("2026-12-29", 30), DailyPick.pick(20816, 30)
		t.expect(a.day == 20816 and a.seed == b.seed, "ISO and unix day agree")
		t.expect(a.level.n == b.level.n and a.level.seed == b.level.seed, "same Atlas level")
		t.expect(a.track.id == b.track.id and a.level.n >= 1 and a.level.n <= 30, "track + range")
	end)
	t.test("respects unlocked bounds and varies across days", function()
		local seenT, seenL, first = false, false, DailyPick.pick(20800, 15, 5)
		for d = 20800, 20840 do
			local p = DailyPick.pick(d, 15, 5)
			t.expect(p.level.n >= 1 and p.level.n <= 15 and p.track.unlock <= 5, "within bounds")
			seenT = seenT or p.track.id ~= first.track.id
			seenL = seenL or p.level.n ~= first.level.n
		end
		t.expect(seenT and seenL, "rotates across days")
		t.expect(DailyPick.pick(1, 0, 0).track.id == RaceTracks[1].id, "clamps low bounds")
	end)
	t.test("resetAt counts seconds to UTC midnight and line formats friends' best", function()
		t.expect(DailyPick.resetAt(0) == 86400 and DailyPick.resetAt(86399) == 1, "resetAt edges")
		t.expect(DailyPick.clock(3661) == "01:01:01", "HH:MM:SS clock")
		t.expect(DailyPick.line(nil) == DailyPick.TEXT.empty, "empty placeholder")
		t.expect(DailyPick.line({ name = "Kai", score = "1:18" }) == "Friends' best: Kai · 1:18")
	end)
end
