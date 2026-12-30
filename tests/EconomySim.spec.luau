-- Economy sanity sim (#1756): a scripted 7-day Kite Rush player on the shipped Config,
-- driven only through the real rules — Rules.trainGain/isUnlocked/unlockZone/buyUpgrade/
-- giftSession/claimGift, Rebirth.perform, DailyStreak.reward, DailySpin.play/grant/spin —
-- with the framework Economy applying every delta, so a NaN/inf/non-integer in any gain
-- or price is rejected before it can reach a balance.
--
-- Player policy (deliberately simple, so a policy change diffs the recorded curve):
--   two 30-minute sessions a day (tools/sim/rules.json's player). Each minute: train the
--   whole minute in the best open zone at the plain stacked gain — no pets, combo or
--   friend bonus, the solo floor — claim every playtime gift that opened, spend every
--   spin the wheel has ready, then buy once in priority order: the next zone the
--   rebirth gate allows, else a rebirth, else one Bigger Kite. Each day opens with the
--   streak reward; day 7 also claims the streak pet (no inventory model: pet gifts and
--   eggs are outside the policy). `now` is active-play seconds — gift clocks and boosts
--   count play minutes, never offline time.
-- Day-end balances and unlock days are golden in tests/fixtures/economy/kite-rush.json;
-- regenerate it with `ECONOMY_CURVE=write lune run tests`. The pace it asserts: Storm
-- Peak inside the first hour (day 1, the spec's documented target), every opened zone
-- in spec order inside the week, and the day-7 streak pet. Deeper zones (canopy on) are
-- recorded, not scheduled — the documented day-3 Reef pace belongs to the pacing spec's
-- hatching player; this policy never hatches, so it is the no-pet floor.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local DailySpin = require("../packages/framework/src/DailySpin")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rebirth = require("../packages/framework/src/Rebirth")
local Rules = require("../templates/simulator/src/shared/Rules")

local Config = require("../games/kite-rush/Config")

local FIXTURE = "tests/fixtures/economy/kite-rush.json"
local DAYS, SESSIONS, MINUTES, CLICKS = 7, 2, 30, 4 -- rules.json's player

local function week(t: any): any
	local economy = Economy.new(Config.currencies)
	local data: any = { currencies = {}, zones = {} }
	local curve = { days = {}, unlocks = {}, rebirths = 0 }
	local seed, now = 7, 0
	local function roll() -- deterministic wheel draw (models/simulator.luau's LCG)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return (seed // 65536) / 32768
	end
	local function zone(): string -- the best open zone by training bonus
		local best = Config.zones[1]
		for _, z in Config.zones do
			if z.bonus > best.bonus and Rules.isUnlocked(Config, data, z.id) then
				best = z
			end
		end
		return best.id
	end
	local function gain(): number -- one tap's Breeze, stacked like gainOf's solo floor
		local stack = Rules.stack(Config, data, {}, 0)
		local boosts = data.questBoosts or {}
		stack.event = { if (boosts.breeze or 0) > now then 1 else 0 }
		return Rules.trainGain(Config, zone(), Multipliers.total(stack))
	end
	local function grant(currency: string, amount: number, reason: string)
		local ok, why =
			economy:apply("sim", data, { currency = currency, amount = amount, reason = reason })
		t.expect(ok, `{reason} grant of {amount} {currency} rejected: {why}`)
	end
	local function finite() -- the sanity check, after every simulated minute
		for _, c in Config.currencies do
			local b = economy:balance(data, c)
			t.expect(b == b and math.abs(b) < math.huge and b >= 0, `{c} is {b}`)
		end
	end
	local function gift(reward: any, day: number) -- mirrors Gifts.pay, minus pets
		if reward.trains then
			grant(Config.train.currency, reward.trains * gain(), "Gift")
		elseif reward.currency then
			grant(reward.currency, reward.amount, "Gift")
		elseif reward.boost then
			data.questBoosts = data.questBoosts or {}
			local left = math.max(now, data.questBoosts[reward.boost] or 0)
			data.questBoosts[reward.boost] = left + reward.minutes * 60
		elseif reward.spin then
			DailySpin.grant(data, day, reward.spin)
		end
	end
	local function spend(day: number)
		local bought = false
		for _, z in Config.zones do -- only the next zone is ever for sale
			if not Rules.isUnlocked(Config, data, z.id) then
				bought = (data.rebirths or 0) >= (z.rebirths or 0)
					and Rules.unlockZone(Config, economy, "sim", data, z.id)
				if bought then
					table.insert(curve.unlocks, { zone = z.id, day = day })
				end
				break
			end
		end
		if not bought and Rebirth.perform(Config.rebirth, economy, "sim", data) then
			data.upgrade = 0 -- server parity: upgrades restart each rebirth
			curve.rebirths += 1
		elseif not bought then
			Rules.buyUpgrade(Config, economy, "sim", data)
		end
	end
	for day = 1, DAYS do
		local streak = Config.liveops.streak
		grant(streak.currency, DailyStreak.reward(streak, day), "Streak")
		if day >= Config.streakGift.day then
			curve.streakPet = Rules.streakGift(Config, data, day)
		end
		for _ = 1, SESSIONS do
			local session = Rules.giftSession(now)
			for _ = 1, MINUTES do
				now += 60
				DailySpin.play(data, day, 60)
				grant(Config.train.currency, gain() * CLICKS * 60, "Train")
				for slot in Rules.gifts(Config) do
					local reward = Rules.claimGift(Config, session, slot, now)
					if reward then
						gift(reward, day)
					end
				end
				while true do -- a real player taps the wheel while it has spins
					local prize =
						DailySpin.spin(data, day, Rules.SPIN.needs, Rules.SPIN.prizes, roll)
					if not prize then
						break
					end
					grant(Config.train.currency, prize.amount * gain(), "Spin")
				end
				spend(day)
				finite()
			end
		end
		local balances = {}
		for _, c in Config.currencies do
			table.insert(balances, economy:balance(data, c))
		end
		table.insert(curve.days, { day = day, rebirths = data.rebirths or 0, balances = balances })
	end
	curve.currencies = Config.currencies
	return curve
end

return function(t)
	local curve
	t.test("kite-rush 7-day sim: finite balances, zones on the documented pace", function()
		curve = week(t)
		local day = {}
		for i, u in curve.unlocks do
			day[u.zone] = u.day
			if i > 1 then
				t.expect(u.day >= curve.unlocks[i - 1].day, "unlocks out of order")
			end
		end
		t.expect(day.peak == 1, `Storm Peak opened day {day.peak or "never"} (documented: ~1h)`)
		t.expect(day.canopy and day.canopy <= 7, "canopy never opened in the week")
		t.expect(curve.rebirths >= 1, "no rebirth in week one")
		t.expect(curve.streakPet == Config.streakGift.pet, "day-7 streak pet")
	end)

	t.test("the recorded curve matches tests/fixtures/economy/kite-rush.json", function()
		t.expect(curve, "sim did not run")
		local json = serde.encode("json", curve, true)
		if process.env.ECONOMY_CURVE == "write" then
			fs.writeFile(FIXTURE, json)
		end
		local expected = fs.isFile(FIXTURE) and serde.decode("json", fs.readFile(FIXTURE))
		t.expect(expected and serde.encode("json", expected, true) == json, `stale {FIXTURE}`)
	end)
end
