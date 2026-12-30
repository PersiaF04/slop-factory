-- RaceTrackGen (#1756): endless circuits past the hand-made six, the same every call, vast
-- laps that grow with n, finite to track 1000 (RaceMapClearance holds them to the map).
local R = require("../templates/simulator/src/shared/RaceTrack")
local Gen = require("../templates/simulator/src/shared/RaceTrackGen")
local TRACKS = require("../templates/simulator/src/shared/RaceTracks")

local SAMPLE = { 7, 8, 9, 10, 11, 12, 13, 20, 30, 45, 60, 100, 250, 500, 999, 1000 }

return function(t)
	t.test("the hand-made six, then generated circuits the same every time", function()
		for n = 1, #TRACKS do
			t.expect(Gen.get(n) == TRACKS[n], `track {n} is RaceTracks[{n}]`)
		end
		t.expect(Gen.get(7).id == "gen7" and Gen.get(7) == Gen.get(7), "track 7 is generated once")
		for _, n in { 7, 42, 1000 } do
			local a, b = Gen.make(n), Gen.make(n)
			for i, p in a.points do
				local q = b.points[i]
				t.expect(p.x == q.x and p.y == q.y and p.z == q.z, `track {n} point {i} repeats`)
			end
		end
	end)

	t.test("vast laps that grow with n, finite out to track 1000", function()
		for _, n in SAMPLE do
			local track = Gen.get(n)
			local len = R.length(track, 400)
			local want = math.max(8000, 0.95 * Gen.target(n)) -- its target, never under 8,000
			t.expect(len >= want and len <= Gen.MAX, `track {n} laps {math.floor(len)} studs`)
			t.expect(track.radius >= R.FLOOR, `track {n}'s tube is above the floor`)
			local x0, x1 = math.huge, -math.huge
			for i = 0, 199 do
				local x = R.at(track, i / 200).x
				x0, x1 = math.min(x0, x), math.max(x1, x)
			end
			t.expect(x1 - x0 >= 2300, `track {n} spans half the map`)
			for _, p in track.points do
				local finite = math.abs(p.x) + math.abs(p.y) + math.abs(p.z) < 1e5 -- NaN fails too
				t.expect(finite and p.y > 200, `track {n} stays finite, out of the cloud sea`)
			end
		end
		t.expect(R.length(Gen.get(60)) > R.length(Gen.get(7)) + 5000, "later tracks reach further")
	end)

	t.test("every track unlocks after the one before it", function()
		for n = 2, 200 do
			t.expect(Gen.unlock(n) > Gen.unlock(n - 1), `track {n} unlocks later`)
		end
	end)
end
