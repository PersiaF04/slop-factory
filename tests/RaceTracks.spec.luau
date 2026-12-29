-- The six Kite Race circuits (#1756 R1): the owner asked for courses across the whole map
-- ("it needs to be more vast"). The Grand Sky Tour circles every island in a ~2 min lap at
-- the ~130 studs/s cruise #1958 flies; the later five each span half the map or more.
local R = require("../templates/simulator/src/shared/RaceTrack")
local TRACKS = require("../templates/simulator/src/shared/RaceTracks")

local CRUISE = 130 -- studs/s, #1958's free-flight cruise the laps are sized for
-- The eight island centres (x, z) and the map's spread (x -2,400..2,200, z -1,200..2,800).
local ISLES = { { -224, 207 }, { 833, -232 }, { 2168, 73 }, { 1974, 1412 } }
for _, c in { { 699, 2752 }, { -1117, 2340 }, { -2340, 901 }, { -1589, -1120 } } do
	table.insert(ISLES, c)
end

local function span(track): (number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 0, 399 do
		local q = R.at(track, i / 400)
		x0, x1, z0, z1 = math.min(x0, q.x), math.max(x1, q.x), math.min(z0, q.z), math.max(z1, q.z)
	end
	return x1 - x0, z1 - z0
end

return function(t)
	t.test("the Grand Sky Tour circles the whole sky past every island", function()
		local grand = TRACKS[1]
		local len = R.length(grand)
		t.expect(len >= 12000 and len <= 16000, `a whole-map lap ({math.floor(len)})`)
		local race = R.LAPS * len / CRUISE
		t.expect(race >= 95 and race <= 125, `~2 min at cruise ({math.floor(race)} s)`)
		for _, c in ISLES do
			local near = math.huge
			for i = 0, 399 do
				local q = R.at(grand, i / 400)
				near = math.min(near, math.sqrt((q.x - c[1]) ^ 2 + (q.z - c[2]) ^ 2))
			end
			t.expect(near < 700, `passes the island at ({c[1]}, {c[2]}): {math.floor(near)} off`)
		end
		local dx, dz = span(grand)
		t.expect(dx > 4000 and dz > 3500, `spans the map ({math.floor(dx)} x {math.floor(dz)})`)
		local m = grand.points[1] -- the mouth hangs over the arcade's race pad
		t.expect(math.sqrt((m.x - 458) ^ 2 + (m.z - 500) ^ 2) < 400, "starts over the pad")
	end)

	t.test("six vast circuits: 8,000+ studs, half the map, rings never thin", function()
		t.expect(#TRACKS == 6, "six tracks")
		for _, track in TRACKS do
			local len = R.length(track)
			t.expect(len >= 8000, `{track.id} laps {math.floor(len)} studs`)
			local dx, dz = span(track)
			t.expect(dx >= 2300 or dz >= 2000, `{track.id} spans half the map`)
			t.expect(track.radius >= R.FLOOR, `{track.id}'s tube is above the floor`)
			t.expect(len / R.CHECKPOINTS <= 700, `{track.id}'s checkpoints sit close enough`)
			for i = 0, 99 do
				t.expect(R.at(track, i / 100).y > 200, `{track.id} dips into the cloud sea`)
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
			"level 1 gets the Grand Sky Tour, 15 gets all"
		)
	end)
end
