--!strict
-- RaceBot (#1756 R2, #1862): the "Patchwork Pilots" — lobby-filler racers that fly the
-- spline at 1.0–1.08 of the track's speed (#1902 R15), seeded, and spend a boost on the
-- straights (0.9–1.0 strung a two-minute cross-map field 13 s apart, #1756). Pure: the
-- server calls step(bot, now, dt) every tick for the bot's position on the tube.
local RaceBot = {}

RaceBot.NAMES =
	table.freeze({ "Patch", "Wisp", "Gale", "Loft", "Drift", "Kite", "Stitch", "Tumble" }) -- one per bot seat (RACERS - 1)

-- A seeded bot: `rng()` in 0..1 sets its pace and how greedy it is for a burst.
function RaceBot.new(rng: () -> number, name: string?): any
	return {
		name = name or "Pilot",
		bot = true,
		u = 0, -- progress along the loop in laps (integer part = laps down)
		pace = 1.0 + 0.08 * rng(), -- varied skill; every bot at least track speed (#1902 R15)
		greed = 0.4 + 0.6 * rng(),
		boostUntil = -1,
		draft = 0,
	}
end

-- Straight enough to spend a burst: the tangent barely turns over the next 0.02 of the loop.
local function straight(S: any, track: any, u: number): boolean
	local a, b = S.at(track, u), S.at(track, u + 0.02)
	local c = S.at(track, u + 0.04)
	local v1x, v1y, v1z = b.x - a.x, b.y - a.y, b.z - a.z
	local v2x, v2y, v2z = c.x - b.x, c.y - b.y, c.z - b.z
	local l1 = math.sqrt(v1x ^ 2 + v1y ^ 2 + v1z ^ 2)
	local l2 = math.sqrt(v2x ^ 2 + v2y ^ 2 + v2z ^ 2)
	if l1 < 1e-4 or l2 < 1e-4 then
		return true
	end
	return (v1x * v2x + v1y * v2y + v1z * v2z) / (l1 * l2) > 0.98
end

-- Advance `bot` dt seconds on `track` (len studs a lap): spend a burst on a straight,
-- then roll a seeded roll for the next one. Returns the tube position.
function RaceBot.step(
	bot: any,
	S: any,
	track: any,
	len: number,
	now: number,
	dt: number,
	rng: () -> number
): any
	local boosting = now < bot.boostUntil
	if
		not boosting
		and now - bot.boostUntil > 2
		and bot.greed > rng()
		and straight(S, track, bot.u % 1)
	then
		bot.boostUntil = now + S.BOOST.seconds
		boosting = true
	end
	bot.u += S.speedOf(track) * bot.pace * (if boosting then S.BOOST.speed else 1) * dt / len
	return S.at(track, bot.u % 1)
end

return table.freeze(RaceBot)
