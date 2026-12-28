-- The six Kite Race circuits (#1756 R1): real laps, unlock order, tubes tighten.
local R = require("../templates/simulator/src/shared/RaceTrack")
local TRACKS = require("../templates/simulator/src/shared/RaceTracks")

return function(t)
	t.test("six circuits, each a real lap that clears the ground", function()
		t.expect(#TRACKS == 6, "six tracks")
		for _, track in TRACKS do
			local len = R.length(track)
			t.expect(len > 700 and len < 1300, `{track.id} lap {math.floor(len)}`)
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
