-- The six Kite Race circuits (#1756 R1): real laps, unlock order, tubes tighten. The Meadow
-- Loop is a world-stud course across the Kite Rush map (#1756): it measured ~900 studs off
-- the pad before, so its lap is held to the cross-map range and a 90-150 s race instead;
-- the later five follow the same pattern round their own islands.
local R = require("../templates/simulator/src/shared/RaceTrack")
local TRACKS = require("../templates/simulator/src/shared/RaceTracks")

return function(t)
	t.test("the Meadow Loop sweeps across the map in a 90-150 s race", function()
		local meadow = TRACKS[1]
		local len = R.length(meadow)
		t.expect(len > 6000 and len < 9000, `a cross-map lap ({math.floor(len)})`)
		local race = R.LAPS * len / R.speedOf(meadow)
		t.expect(race >= 90 and race <= 150, `the race at cruising ({math.floor(race)} s)`)
		-- It weaves past the hub, Windy Cliffs, Storm Peak and Crystal Canopy (map centres).
		for _, c in { { -224, 207 }, { 833, -232 }, { 2168, 73 }, { 1974, 1412 } } do
			local near = math.huge
			for i = 0, 399 do
				local q = R.at(meadow, i / 400)
				near = math.min(near, math.sqrt((q.x - c[1]) ^ 2 + (q.z - c[2]) ^ 2))
			end
			t.expect(near < 600, `passes the island at ({c[1]}, {c[2]}): {math.floor(near)} off`)
		end
		-- The mouth hangs over the arcade's race pad (spec world.arcade + the pad's pose).
		local m = meadow.points[1]
		t.expect(math.sqrt((m.x - 458) ^ 2 + (m.z - 500) ^ 2) < 400, "starts over the pad")
	end)

	t.test("six circuits, each a real lap that clears the ground", function()
		t.expect(#TRACKS == 6, "six tracks")
		for _, track in TRACKS do
			local len = R.length(track)
			-- World-stud courses across the map now (#1756): each race at cruising lasts
			-- 90-150 s, not the old ~900-stud laps.
			local race = R.LAPS * len / R.speedOf(track)
			t.expect(race >= 90 and race <= 150, `{track.id} races {math.floor(race)} s`)
			for i = 0, 99 do
				t.expect(R.at(track, i / 100).y > track.radius, `{track.id} dips into the ground`)
			end
		end
	end)

	t.test("unlocks climb and tubes tighten track by track", function()
		for i = 2, #TRACKS do
			t.expect(TRACKS[i].unlock > TRACKS[i - 1].unlock, "unlock order")
			t.expect(TRACKS[i].radius < TRACKS[i - 1].radius, "tighter tube")
		end
		t.expect(
			#R.unlocked(TRACKS, 1) == 1 and #R.unlocked(TRACKS, 15) == 6,
			"level 1 gets Meadow, 15 gets all"
		)
	end)
end
