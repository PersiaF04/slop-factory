--!strict
-- RaceTrackGen (#1756): endless Kite Race circuits. Tracks 1-6 are shared/RaceTracks; track
-- n past them comes from (n, SEED): 5-8 of the zone and outer islands, ordered by bearing
-- round the map's centre (a loop that never crosses itself), swing points between them that
-- dive or climb, scaled out to target(n) studs (later tracks reach further), then lifted
-- wherever a ring would come within 40 studs of an OBSTACLES cylinder. Pure, deterministic.
local RaceTrack = require("./RaceTrack")
local RaceTracks = require("./RaceTracks")

local Gen = {}
Gen.SEED = 1756
-- Rounds race pick()'s track once client/RaceFly flies the synced `track` (Devin, #1958);
-- until then RaceFly flies RaceTracks[1], so every round does.
Gen.ROTATE = false
Gen.MAX = 25000 -- studs: the longest lap, ~190 s at the 130 studs/s cruise
Gen.CENTRE = { x = -100, z = 800 } -- the middle of the map (x -2,400..2,200, z -1,200..2,800)
local SCALE = (RaceTrack :: any).RING_SCALE or 2.5 -- #1958: ring radius over tube radius

-- Bearings come from these (x, z): the eight zone islands, then the eight outer islets.
-- stylua: ignore start
local ISLES = { { -224, 207 }, { 833, -232 }, { 2168, 73 }, { 1974, 1412 }, { 699, 2752 }, { -1117, 2340 },
	{ -2340, 901 }, { -1589, -1120 }, { -345, -1992 }, { -3017, -679 }, { 3693, 206 }, { -845, 3174 },
	{ 1859, -2444 }, { 524, -2663 }, { -2419, -1419 }, { -303, 3485 } }
-- x, z, radius, top: a cylinder per island, bridge and islet of games/kite-rush/map.
local OBSTACLES = {
	0, 300, 600, 270,  810, -240, 810, 270,  2450, 150, 600, 520,  1900, 1650, 490, 560,  450, 2950, 590, 660,  -2550, 650, 600, 810,
	-1450, -1350, 530, 820,  -1350, 2250, 470, 470,  630, -40, 60, 370,  930, 890, 90, 340,  10, 440, 90, 330,  -290, 880, 70, 380,
	-360, 750, 80, 410,  1490, 370, 90, 330,  1300, 420, 40, 310,  -510, 670, 40, 450,  -180, -440, 40, 290,  190, -70, 40, 280,
	990, -90, 40, 270,  180, 300, 100, 400,  440, 770, 250, 290,  -450, 650, 180, 320,  -230, -240, 200, 200,  -490, 80, 160, 340,
	410, 730, 200, 270,  720, -740, 230, 420,  970, 150, 210, 310,  930, -860, 230, 300,  620, -660, 250, 450,  1360, 10, 190, 450,
	2710, -380, 220, 450,  3020, 150, 210, 450,  2970, 10, 170, 370,  2260, -430, 250, 360,  1520, -150, 210, 410,  2300, 650, 170, 470,
	-320, -1850, 30, 190,  3450, 220, 30, 550,  -910, 2070, 40, 480,  -910, 2070, 30, 520,  1880, -2190, 30, 480,  480, -2400, 30, 610,
	-350, -1990, 390, 160,  -3020, -680, 350, 440,  3690, 210, 710, 520,  -850, 3170, 390, 490,  1860, -2440, 740, 450,  520, -2660, 770, 570,
	-2420, -1420, 360, 100,  -300, 3490, 540, 530,  -1840, -370, 590, 620,  290, 1450, 90, 390,  180, 1180, 100, 360,  1740, -40, 510, 310,
	2160, 920, 540, 350,  1230, 2290, 730, 390,  -490, 2600, 720, 430,  -1990, 1480, 750, 480,  -1970, -380, 850, 610,  270, 1230, 690, 360,
}
local FIRST = { "Cirrus", "Zephyr", "Nimbus", "Breeze", "Comet", "Lantern", "Thistle", "Puffin", "Saffron", "Marble" }
local LAST = { "Sweep", "Circuit", "Ribbon", "Spiral", "Run", "Loop", "Dash", "Tangle", "Glide", "Wander" }
-- stylua: ignore end

-- Park-Miller: integer-exact in doubles, the same stream on every server and in specs.
local function stream(seed: number): () -> number
	local s = seed % 2147483646 + 1
	return function(): number
		s = s * 48271 % 2147483647
		return s / 2147483647
	end
end

-- Lap length track n aims for: 12,000 studs at track 7, 300 more a track, under MAX.
function Gen.target(n: number): number
	return math.min(Gen.MAX - 1000, 12000 + 300 * (n - 7))
end

-- The race level track n opens at: RaceTracks' own, then every second level past 15.
function Gen.unlock(n: number): number
	return if n <= #RaceTracks then RaceTracks[n].unlock else 15 + 2 * (n - #RaceTracks)
end

-- How many tracks race level `level` has opened (never fewer than one).
function Gen.count(level: number): number
	local n = 1
	while Gen.unlock(n + 1) <= level do
		n += 1
	end
	return n
end

-- The race level tracks open by: MinigameStats' curve (level n at 25·(n−1)² xp) without its
-- MAX_LEVEL cap, so a new circuit keeps opening forever.
function Gen.level(xp: number): number
	return math.floor(math.sqrt(math.max(0, xp) / 25)) + 1
end

-- Track of the Day: a seeded pick of the first 60 tracks for UTC `day` (os.time() // 86400),
-- open to every racer whatever their level.
function Gen.daily(day: number): number
	-- A square in the seed: a linear one walks neighbouring days round a few tracks.
	return 1 + math.floor(stream(Gen.SEED + day % 65536 * (day % 65536) * 7919 + day)() * 60)
end

-- The track a round races for `data` on `day`: the Grand Sky Tour before a first race, then
-- today's Track of the Day until it's finished (data.raceDaily), then the newest opened.
function Gen.pick(data: any, day: number): number
	local race = data and data.minigames and data.minigames.race
	if not race then
		return 1
	end
	return if data.raceDaily ~= day then Gen.daily(day) else Gen.count(Gen.level(race.xp or 0))
end

-- Track n for a synced id ("grand", "gen42"), nil when unknown.
function Gen.find(id: string): number?
	for n, t in RaceTracks do
		if t.id == id then
			return n
		end
	end
	local n = tonumber(string.match(id, "^gen(%d+)$"))
	return if n and n > #RaceTracks then n else nil
end

-- Lifts the points bracketing every stretch whose ring would meet an obstacle.
local function clear(track: any)
	local need = track.radius * SCALE + 40
	for _ = 1, 80 do
		local pts, lifted = track.points, false
		local m = math.ceil(RaceTrack.length(track, 60) / 30)
		for i = 0, m - 1 do
			local q = RaceTrack.at(track, i / m)
			for o = 1, #OBSTACLES, 4 do
				local ox, oz, r, top = table.unpack(OBSTACLES, o, o + 3)
				local deficit = top + need - q.y
				if deficit > 0 and (q.x - ox) ^ 2 + (q.z - oz) ^ 2 < (r + need) ^ 2 then
					local k = math.floor(i / m * #pts)
					for j = k - 1, k + 2 do
						pts[j % #pts + 1].y += math.min(deficit, 40)
					end
					lifted = true
					break
				end
			end
		end
		if not lifted then
			return
		end
	end
end

-- Generated track n (> #RaceTracks): { id, name, unlock, radius, points } like RaceTracks.
local cache: { [number]: any } = {}
function Gen.make(n: number): any
	local rng, c = stream(Gen.SEED * 7919 + n * 104729), Gen.CENTRE
	local order, picks = table.clone(ISLES), {} -- a seeded 5-8 of the sixteen
	for i = #order, 2, -1 do
		local j = 1 + math.floor(rng() * i)
		order[i], order[j] = order[j], order[i]
	end
	for i = 1, 5 + math.floor(rng() * 4) do
		local x, z = order[i][1] - c.x, order[i][2] - c.z
		picks[i] = { t = math.atan2(z, x), d = math.sqrt(x * x + z * z) }
	end
	table.sort(picks, function(a, b) -- by bearing: a loop round the centre never crosses
		return a.t < b.t
	end)
	local reach = 1 + 0.6 * math.min(1, (n - #RaceTracks) / 60) -- later tracks swing wider
	local polar = {}
	for i, a in picks do
		local b = picks[i % #picks + 1]
		local gap, swings =
			(b.t - a.t) % (2 * math.pi), if (b.t - a.t) % (2 * math.pi) > 1.4 then 2 else 1
		table.insert(
			polar,
			{ t = a.t, d = (a.d + 300 + 300 * rng()) * reach, y = 280 + 520 * rng() }
		)
		for s = 1, swings do -- swing points between islands: a dive low or a climb high
			local w = s / (swings + 1)
			local y = if rng() < 0.5 then 230 + 120 * rng() else 650 + 300 * rng()
			local d = (a.d + (b.d - a.d) * w + 300 + 400 * rng()) * reach
			table.insert(polar, { t = a.t + gap * w, d = d, y = y })
		end
	end
	local radius = math.max(RaceTrack.FLOOR, 20 - (n - 7) // 8)
	local name = `{FIRST[1 + math.floor(rng() * #FIRST)]} {LAST[1 + math.floor(rng() * #LAST)]} {n}`
	-- Generated laps are the vast circuits: they set SPEED like the Grand Tour's
	-- ("~190 s at the 130 studs/s cruise", MAX; RaceTrack.speedOf expects it).
	local track, k =
		{
			id = `gen{n}`,
			name = name,
			unlock = Gen.unlock(n),
			radius = radius,
			speed = RaceTrack.SPEED,
		}, 1
	for _ = 1, 4 do -- scale the reach until the lap measures target(n)
		track.points = {}
		for i, q in polar do
			track.points[i] =
				{ x = c.x + math.cos(q.t) * q.d * k, y = q.y, z = c.z + math.sin(q.t) * q.d * k }
		end
		k *= Gen.target(n) / RaceTrack.length(track, 60)
	end
	clear(track)
	return track
end

-- Track n of the endless list: hand-made through #RaceTracks, generated (and kept) past it.
function Gen.get(n: number): any
	if n <= #RaceTracks then
		return RaceTracks[n]
	end
	cache[n] = cache[n] or table.freeze(Gen.make(n))
	return cache[n]
end

return table.freeze(Gen)
