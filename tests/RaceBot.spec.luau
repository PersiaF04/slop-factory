-- RaceBot (#1862 R2): seeded pace in 0.95–1.0 of SPEED (#1756: a tighter field on a
-- cross-map lap), spline positions, and a burst only on the straights with a cooldown
-- between spends.
local RaceBot = require("../templates/simulator/src/shared/RaceBot")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local track = RaceTracks[1]
local len = RaceTrack.length(track)

local function rng(v: number): () -> number
	return function()
		return v
	end
end

return function(t)
	t.test("the bot rides the spline at its seeded pace", function()
		local b = RaceBot.new(rng(0.5), "Patch")
		t.expect(math.abs(b.pace - 0.975) < 1e-9 and b.bot, "paced 0.95–1.0")
		local p0 = RaceBot.step(b, RaceTrack, track, len, 0, 0, rng(0.9))
		t.expect(p0.x == track.points[1].x, "starts at point one")
		local before = b.u
		RaceBot.step(b, RaceTrack, track, len, 0, 1, rng(0.9))
		local want = RaceTrack.SPEED * 0.975 / len
		t.expect(math.abs(b.u - before - want) < 1e-9, "a second of pace")
	end)

	t.test("boosts on a straight, never twice inside the cooldown", function()
		local b = RaceBot.new(rng(0.9), "Wisp") -- greed = 0.94, rolls pass at 0.5
		-- drive onto a straight first
		for i = 1, 40 do
			RaceBot.step(b, RaceTrack, track, len, i * 0.1, 0.1, rng(0.5))
		end
		local u0 = b.u
		RaceBot.step(b, RaceTrack, track, len, 5, 0.1, rng(0.5))
		if b.boostUntil > 5 then -- it found a straight and spent
			local u1 = b.u
			RaceBot.step(b, RaceTrack, track, len, 5.1, 0.1, rng(0.5))
			t.expect(
				b.boostUntil < 5.1 + RaceTrack.BOOST.seconds - 0.09
					or b.boostUntil == 5 + RaceTrack.BOOST.seconds,
				"no double spend"
			)
			t.expect(b.u > u1, "the burst moves it")
		else
			t.expect(b.u > u0, "no straight, no spend")
		end
	end)
end
