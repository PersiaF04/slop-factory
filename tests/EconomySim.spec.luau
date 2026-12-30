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
--   streak reward; day 7 also claims the streak pet (pet gifts are outside the policy).
--   `now` is active-play seconds — gift clocks and boosts count play minutes, never
--   offline time.
-- The stall nudge is in the policy (#1756): parked ten minutes at a zone it can't
-- afford with no hatch yet, the server nudges once — modelled as one scripted hatch
-- through the real Rules.hatch, and from then on the player hatches any owned egg
-- that can still improve its equipped set (the pacing model's policy,
-- tools/sim/models/simulator.luau). Before the nudge the player never hatches.
-- Day-end balances and unlock days are golden in tests/fixtures/economy/kite-rush.json;
-- regenerate it with `ECONOMY_CURVE=write lune run tests`. The pace it asserts: Storm
-- Peak inside the first hour (day 1, the spec's documented target), every opened zone
-- in spec order inside the week, the Reef by day 7 (the nudged player makes it; the
-- no-pet floor it fixes never did), and the day-7 streak pet.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Collectibles = require("../packages/framework/src/Collectibles")
local DailySpin = require("../packages/framework/src/DailySpin")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")
local Inventory = require("../packages/framework/src/Inventory")
local Multipliers = require("../packages/framework/src/Multipliers")
local Odds = require("../packages/framework/src/Odds")
local Rebirth = require("../packages/framework/src/Rebirth")
local HatchNudge = require("../templates/simulator/src/shared/HatchNudge")
local Rules = require("../templates/simulator/src/shared/Rules")

local Config = require("../games/kite-rush/Config")

local FIXTURE = "tests/fixtures/economy/kite-rush.json"
local DAYS, SESSIONS, MINUTES, CLICKS = 7, 2, 30, 4 -- rules.json's player

local function week(t: any): any
	local economy = Economy.new(Config.currencies)
	local inventory = Inventory.new({
		collection = Collectibles.new(Config.collection),
		capacity = Config.inventory.capacity,
		slots = Config.inventory.slots,
	})
	local pools = {}
	for _, egg in Rules.eggs(Config) do
		pools[egg.id] = Collectibles.new(Rules.eggPool(Config, egg.id))
	end
	local data: any = { currencies = {}, zones = {} }
	local curve = { days = {}, unlocks = {}, rebirths = 0 }
	local seed, now, stalled = 7, 0, 0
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
		local stack = Rules.stack(Config, data, inventory:bonuses(data), 0)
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
	local function hatch(egg: any) -- one egg at its live price; the best pets stay equipped
		local uid = Rules.hatch(Config, economy, inventory, "sim", data, function()
			return Odds.roll(pools[egg.id], 1, roll).id
		end, Rules.eggCost(Config, egg, data))
		if uid then
			local owned = {}
			for id, item in data.inventory do
				local known = inventory.collection.byId[item.id]
				table.insert(
					owned,
					{ uid = id, bonus = item.power or (known and known.bonus) or 0 }
				)
			end
			table.sort(owned, function(a, b)
				return a.bonus > b.bonus
			end)
			for index, item in owned do
				inventory:setEquipped(data, item.uid, index <= Config.inventory.slots)
			end
		end
		return uid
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
		-- A nudged player keeps hatching (#1756): the cheapest owned-zone egg whose pool
		-- can still beat the worst equipped pet, like the pacing model's egg goals.
		if data.hatchNudge then
			local equipped, worst = inventory:equipped(data), math.huge
			for _, pet in equipped do
				worst = math.min(worst, pet.bonus or 0)
			end
			local cheapest: any = nil
			for _, egg in Rules.eggs(Config) do
				if Rules.isUnlocked(Config, data, egg.id) then
					local top = 0
					for _, item in Rules.eggPool(Config, egg.id).collectibles do
						top = math.max(top, item.bonus or 0)
					end
					local room = #equipped < Config.inventory.slots or top > worst
					local cost = Rules.eggCost(Config, egg, data)
					if room and (not cheapest or cost < cheapest.cost) then
						cheapest = { egg = egg, cost = cost }
					end
				end
			end
			if cheapest then
				hatch(cheapest.egg)
			end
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
				-- The stall detector (#1756): parked at the next zone the rebirth gate
				-- allows while it stays unaffordable — the sim's player is always "at"
				-- its gate, so each priced-out minute is a minute of stall.
				local gate
				for _, z in Config.zones do
					if not Rules.isUnlocked(Config, data, z.id) then
						gate = if (data.rebirths or 0) >= (z.rebirths or 0) then z else nil
						break
					end
				end
				stalled = if gate
						and (data.currencies[Config.train.currency] or 0) < gate.cost
					then stalled + 60
					else 0
				if HatchNudge.shouldNudge(stalled, HatchNudge.hatched(data), data.hatchNudge) then
					data.hatchNudge = true -- once ever, like the save flag the server sets
					curve.nudged = { day = day, at = now }
					hatch(Rules.eggs(Config)[1]) -- the hub's egg, always the nearest
				end
			end
		end
		local balances = {}
		for _, c in Config.currencies do
			table.insert(balances, economy:balance(data, c))
		end
		table.insert(curve.days, { day = day, rebirths = data.rebirths or 0, balances = balances })
	end
	curve.currencies = Config.currencies
	curve.hatched = data.hatched or 0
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

	t.test("the gate stall nudges once, and the hatching player reaches the Reef", function()
		t.expect(curve, "sim did not run")
		t.expect(curve.nudged ~= nil, "ten priced-out minutes never nudged")
		t.expect((curve.hatched or 0) >= 1, "the nudged player never hatched")
		local day = {}
		for _, u in curve.unlocks do
			day[u.zone] = u.day
		end
		t.expect(day.reef and day.reef <= 7, `Reef opened day {day.reef or "never"}, not by 7`)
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
