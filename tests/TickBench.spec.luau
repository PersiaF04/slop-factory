-- Server tick bench (#1756): a busy second of Kite Rush's real per-tick work at 40
-- players, held under a measured p95 budget. There is no one scheduler — the benched
-- "tick" is one second of the real loops at their real rates:
--   * RunService.Heartbeat → KiteDive.step (init.server.luau:2094): per-frame sampling,
--     plausibility and ring crossings for every live diver, the settle that pays.
--   * The 10 Hz race loop → RaceRound.tick (init.server.luau:2701): RaceBot spline steps,
--     checkpoints, drafting, the once-a-second RaceSync publish.
--   * The 1 Hz player sweep (init.server.luau:774): perks, eggs, quests, zone flags,
--     achievements, onboarding, the auto-train grant — the real calls, call-for-call.
-- Remote fires / DataStore saves are stubbed I/O; the compute is what is timed.
-- BUDGET_MS 20 ≈ 2.7x the measured p95 of 7.3 ms (p50 5.2, max 9.9; see the PR body).
local Achievements = require("../templates/simulator/src/shared/Achievements")
local Config = require("../games/kite-rush/Config")
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local Economy = require("../packages/framework/src/Economy")
local KiteDive = require("../templates/simulator/src/server/KiteDive")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local Multipliers = require("../packages/framework/src/Multipliers")
local Onboarding = require("../packages/framework/src/Onboarding")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Quests = require("../packages/framework/src/Quests")
local RaceBot = require("../templates/simulator/src/shared/RaceBot")
local RaceLoop = require("../templates/simulator/src/shared/RaceLoop")
local RaceRound = require("../templates/simulator/src/server/RaceRound")
local RaceSync = require("../templates/simulator/src/shared/RaceSync")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTrackGen = require("../templates/simulator/src/shared/RaceTrackGen")
local Rules = require("../templates/simulator/src/shared/Rules")
local Skydive = require("../templates/simulator/src/shared/Skydive")
local Tour = require("../templates/simulator/src/shared/Tour")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")
local ZoneMap = require("../templates/simulator/src/shared/ZoneMap")

local PLAYERS, TICKS, BUDGET_MS = 40, 200, 20
local FRAME, PAD, LAND = 1 / 60, { x = 2000, y = 235, z = 300 }, Config.dive.land
local now, where, t0, players, saves = 0, {}, {}, {}, {}
local function noop() end
local function c(v) -- a constant dep
	return function()
		return v
	end
end

local economy = Economy.new(Config.currencies, noop)
local tracker = Achievements.tracker(Config, function(d, zone) -- Unlocks.start's `open`
	return Rules.isUnlocked(Config, d, zone)
end)
local hooks = { analytics = { custom = noop, onboarding = noop }, grant = noop }
local onboarding = Onboarding.new({ steps = Tour.steps(Config) }, hooks)
for i = 1, PLAYERS do
	local p = { UserId = 100 + i, Name = `runner{i}`, DisplayName = `runner{i}`, attrs = {} }
	function p.GetAttribute(s, k)
		return s.attrs[k]
	end
	function p.SetAttribute(s, k, v)
		s.attrs[k] = v
	end
	local d = Rules.defaults(Config) -- a mature save: zones, pets, perks
	d.rebirths, d.upgrade, d.reach = i % 12, 20 + i, 2 + i % 25
	d.currencies.Breeze, d.perkTree = 1e7 * i, { gust = 5, tailwind = 4, knots = i % 4 }
	d.zones = { cliffs = true, peak = true, canopy = i % 3 > 0 or nil }
	d.inventory = { { uid = "a", id = "gale_moth", equipped = true, power = 0.5, form = "golden" } }
	Quests.refresh(d, Config.quests, p.UserId, os.time())
	players[i], saves[p], where[p] = p, d, PAD
	onboarding.start(p, i > 8) -- eight guided runs, the rest returning saves
end

local dive = KiteDive.new(Config.dive, Skydive, DiveScore, {
	jumps = c({ PAD }),
	land = c(LAND),
	seed = c(7),
	gain = c(2),
	name = c("runner"),
	broadcast = noop,
	now = function()
		return now
	end,
	at = function(p) -- glide the pad → target line over ~90 s; a fresh sample each frame
		local a, k = where[p], math.min(1, (now - (t0[p] or now)) / 90)
		return {
			x = a.x + (LAND.x - a.x) * k,
			y = a.y + (LAND.y - a.y) * k,
			z = a.z + (LAND.z - a.z) * k,
		}
	end,
	place = function(p, drop)
		where[p], t0[p] = drop, now
	end,
	send = function(p, kind) -- a finished run teleports the character home to the pad
		if kind == "end" then
			where[p], t0[p] = PAD, nil
		end
	end,
	pay = function(p, breeze) -- dive payouts run the economy like a Train does
		economy:apply(p, saves[p], { currency = "Breeze", amount = breeze, reason = "Gameplay" })
	end,
})

math.randomseed(42) -- RaceBot's die; deterministic keeps the bench stable
local track = RaceTrackGen.get(1)
local len = RaceTrack.length(track)
local round = RaceRound.new({
	S = RaceTrack,
	track = track,
	hub = { begin = c(true), leave = noop },
	sync = function(lobby, r, _, extra) -- the once-a-second RaceSync publish
		local loop = r and r.loop
		for p in lobby do
			RaceSync.fields(loop, track.id, r and #r.racers or 0, loop and loop.racer(p), extra)
		end
	end,
	start = function(lobby) -- join readied players, top the field up with seeded bots
		local loop, field = RaceLoop.new(RaceTrack, track), {}
		for p in lobby do
			field[#field + 1] = p
			loop.join(p)
		end
		for i = 1, RaceRound.RACERS - #field do
			field[#field + 1] = RaceBot.new(math.random, RaceBot.NAMES[i])
			loop.join(field[#field], field[#field])
		end
		return { loop = loop, racers = field }
	end,
	pos = function(_id, r, at, dt) -- bots ride the spline; players ride the clock
		if r.bot then
			return RaceBot.step(r.bot, RaceTrack, track, len, at, dt, math.random)
		end
		return RaceTrack.at(track, now * RaceTrack.speedOf(track) / len % 1)
	end,
	speed = function(p, m)
		p:SetAttribute("RaceSpeed", m)
	end,
	prog = function(p, run)
		p:SetAttribute("RaceLap", run.lap)
		p:SetAttribute("RaceNext", run.next)
	end,
	finish = c({}),
})

-- The 1 Hz sweep's per-player body (init.server.luau:777), the real calls it makes.
local function sweep(p: any, d: any)
	for _, node in PerkTree.nodes(Config) do
		p:SetAttribute(`Perk_{node.id}`, PerkTree.level(d, node))
	end
	for _, egg in Rules.eggs(Config) do
		p:SetAttribute(`EggPity_{egg.id}`, Rules.pityLeft(d, Config, egg.id))
		p:SetAttribute(`EggCost_{egg.id}`, Rules.eggCost(Config, egg, d))
	end
	local stack = Rules.stack(Config, d, Rules.petBonuses(Config, {}, d), 0)
	stack.event = Rules.eventBonuses(LiveEvents, os.time())
	local perTap = Rules.trainGain(Config, "meadow", Multipliers.total(stack))
	for _, zone in Config.zones do
		p:SetAttribute(`Zone_{zone.id}`, Rules.isUnlocked(Config, d, zone.id))
	end
	ZoneMap.setFlags(Config, p, ZoneGen.id, Rules.farthest(Config, d))
	tracker.check(p, d, os.time())
	onboarding.tick(p)
	for _, id in Tour.reached(Config, d, 1) do
		onboarding.did(p, id)
	end
	onboarding.publish(p)
	economy:apply(p, d, { currency = Config.train.currency, amount = perTap, reason = "Gameplay" }) -- auto-train
	Quests.progress(d, "earn", perTap)
end

local function tick() -- one busy second of the server at 40 players
	for f = 1, 60 do
		now += FRAME
		dive.step(FRAME)
		if f % 6 == 0 then
			round.tick(now, 0.1)
		end
	end
	for i, p in players do
		dive.start(p) -- a finished run re-drops; mid-dive or cooling down: a no-op
		sweep(p, saves[p])
		if i <= 3 then -- three players race; bots top the field up to RACERS
			round.ready(p, now) -- the card's hold ends; the pad readies the next round
		end
	end
end

return function(t)
	t.test("a busy-second tick at 40 players stays under the measured budget", function()
		local ms = {}
		for i = 1, TICKS + 15 do -- 15 warm-up ticks, then measure
			local started = os.clock()
			tick()
			if i > 15 then
				table.insert(ms, (os.clock() - started) * 1000)
			end
		end
		table.sort(ms)
		local p50, p95 = ms[TICKS // 2], ms[math.ceil(TICKS * 0.95)]
		print(`tick bench: {PLAYERS}p p50 {p50} ms, p95 {p95} ms, max {ms[TICKS]} ms`)
		t.expect(p95 <= BUDGET_MS, `p95 {p95} ms per tick over the {BUDGET_MS} ms budget`)
	end)
end
