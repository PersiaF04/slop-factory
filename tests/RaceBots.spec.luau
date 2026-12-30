-- RaceBots (#1756): the Patchwork Pilots driven headless the way the server drives
-- them — RaceBot.step for the tube position, RaceLoop.pass for the gates. A bot must
-- finish inside the round's own cap, score the gates one at a time in order, and a
-- full eight-seat field must never stall on a gate.
local RaceBot = require("../templates/simulator/src/shared/RaceBot")
local RaceLoop = require("../templates/simulator/src/shared/RaceLoop")
local RaceRound = require("../templates/simulator/src/server/RaceRound")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTrackGen = require("../templates/simulator/src/shared/RaceTrackGen")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local S, DT = RaceTrack, 0.1 -- the server's tick

local function stream(seed: number): () -> number -- Park-Miller, like RaceTrackGen's
	local s = seed % 2147483646 + 1
	return function(): number
		s = s * 48271 % 2147483647
		return s / 2147483647
	end
end

-- `n` seeded bots joined into a fresh loop — deps.start's field for a bot-only seat.
local function botField(track: any, n: number, seed: number)
	local loop, racers, rngs = RaceLoop.new(S, track), {}, {}
	for i = 1, n do
		local bot = RaceBot.new(stream(seed + i * 97), RaceBot.NAMES[i])
		racers[i], rngs[i] = bot, stream(seed * 3 + i * 131)
		loop.join(bot, bot)
	end
	return loop, racers, rngs
end

-- One server tick: step every unplaced bot, score the pass, place the finishers.
-- `trace` records each racer's (lap, next) scalar before the pass when given.
local function tick(
	loop: any,
	racers: any,
	track: any,
	len: number,
	now: number,
	rngs: any,
	trace: any?
)
	for i, bot in racers do
		local r = loop.racer(bot)
		if r and not r.place then
			if trace then
				local seq = trace[i]
				seq[#seq + 1] = (r.run.lap - 1) * S.CHECKPOINTS + r.run.next
			end
			local pos = RaceBot.step(bot, S, track, len, now, DT, rngs[i])
			if loop.pass(bot, pos) == "finish" then
				loop.place(bot)
			end
		end
	end
	loop.draft(DT)
end

-- Drive the field until every racer places or the round's DNF cap runs out.
local function runToCap(loop: any, racers: any, track: any, rngs: any, trace: any?)
	local len = S.length(track)
	for step = 1, math.ceil(S.cap(track) / DT) do
		tick(loop, racers, track, len, step * DT, rngs, trace)
	end
end

return function(t)
	t.test("every bot finishes every circuit inside the round's own cap", function()
		local tracks = {}
		for n = 1, #RaceTracks do
			tracks[n] = RaceTrackGen.get(n)
		end
		for _, n in { 7, 15, 30, 60 } do -- the Track of the Day's generated range
			tracks[#tracks + 1] = RaceTrackGen.get(n)
		end
		for _, track in tracks do
			-- Generated laps are the vast circuits: they cruise at SPEED like the
			-- Grand Tour ("~190 s at the 130 studs/s cruise", Gen.MAX).
			t.expect(S.speedOf(track) == S.SPEED, `{track.id} cruises at race speed`)
			local loop, racers, rngs = botField(track, RaceRound.RACERS, 11)
			runToCap(loop, racers, track, rngs)
			for _, bot in racers do
				t.expect(loop.racer(bot).place ~= nil, `{track.id}: {bot.name} placed`)
			end
		end
	end)

	t.test("gate passes land one at a time, in order — no skips, no rewinds", function()
		for _, n in { 1, 6, 30 } do -- the Grand Tour, the Toaster Orbit, a generated lap
			local track = RaceTrackGen.get(n)
			local loop, racers, rngs = botField(track, RaceRound.RACERS, 200 + n)
			local trace = {}
			for i in racers do
				trace[i] = {}
			end
			runToCap(loop, racers, track, rngs, trace)
			for i, bot in racers do
				local r, order, prev = loop.racer(bot), {}, nil
				for _, s in trace[i] do
					if s ~= prev then -- the scalar only moves on a scored gate
						order[#order + 1], prev = s, s
					end
				end
				-- LAPS*CHECKPOINTS scalars: the finished wrap (lap+1, next=1) never
				-- reaches the trace — pos isn't sampled once the pass places.
				t.expect(
					#order == S.LAPS * S.CHECKPOINTS and r.place ~= nil,
					`{track.id}: {bot.name} scored each of {#order} gates once`
				)
				for j = 2, #order do
					t.expect(order[j] == order[j - 1] + 1, `{track.id}: {bot.name} next={order[j]}`)
				end
			end
		end
	end)

	t.test("eight bots never camp a gate — the round's field finishes whole", function()
		local track = RaceTracks[1] -- the Grand Sky Tour
		local loop, racers, rngs = botField(track, RaceRound.RACERS, 7)
		local trace = {}
		for i in racers do
			trace[i] = {}
		end
		-- The honest stall bound: the longest arc between rings at the slowest
		-- cruise (pace >= 1.0; bursts only hurry it), plus half again.
		local arc = 0
		for k = 1, S.CHECKPOINTS do
			local a, d = S.at(track, (k - 1) / S.CHECKPOINTS), 0
			for j = 1, 40 do
				local b = S.at(track, (k - 1 + j / 40) / S.CHECKPOINTS)
				d += math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2 + (b.z - a.z) ^ 2)
				a = b
			end
			arc = math.max(arc, d)
		end
		local stall = math.ceil(1.5 * arc / (S.speedOf(track) * DT))
		runToCap(loop, racers, track, rngs, trace)
		for i, bot in racers do
			local r, run, worst = loop.racer(bot), trace[i], 0
			t.expect(r.place ~= nil, `{bot.name} placed — the field finishes whole`)
			for j = 2, #run do
				worst = if run[j] == run[j - 1] then worst + 1 else 0
				t.expect(run[j] >= run[j - 1], `{bot.name} never rewinds`)
			end
			t.expect(worst < stall, `{bot.name} camps a gate {worst} ticks (bound {stall})`)
		end
	end)
end
