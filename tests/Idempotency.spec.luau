-- Claim idempotency (#1756): every purchase-like grant pays once. A second intent in the same
-- tick gets an honest "already claimed" verdict (a kind, a reason or nil), never a second
-- grant; where the marker lives on the save (`redeemed`, `daily.day`, `claimed`, `used`,
-- `_purchases`) a save + reload still grants nothing. Handlers run at the injected-deps level.
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local DailySpin = require("../packages/framework/src/DailySpin")
local Economy = require("../packages/framework/src/Economy")
local EventQuests = require("../templates/simulator/src/shared/EventQuests")
local Gifts = require("../templates/simulator/src/server/Gifts")
local LiveOps = require("../packages/framework/src/LiveOps")
local Quests = require("../packages/framework/src/Quests")
local Receipts = require("../packages/framework/src/Receipts")
local Rules = require("../templates/simulator/src/shared/Rules")
local SkyJourney = require("../templates/simulator/src/shared/SkyJourney")

local DAY = 86400

-- What a save + reload keeps: a deep copy, the shape a DataStore round-trip returns.
local function reload(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = reload(v)
	end
	return out
end

local function noop() end
local inventory = {
	add = function()
		return true
	end,
}

return function(t)
	t.test("redeem code: the same claim twice in a tick grants once", function()
		local cfg = { codes = { { code = "L", reward = { currency = "B", amount = 250 } } } }
		local economy, data = Economy.new({ "B" }), { redeemed = {}, currencies = { B = 0 } }
		local function handler(d: any) -- RedeemCode's grant path in init.server
			local r = Rules.redeem(cfg, d, "l", 50)
			if r.ok and r.reward.currency then
				economy:apply("p", d, { currency = "B", amount = r.reward.amount, reason = "Code" })
			end
			return r
		end
		t.expect(handler(data).ok, "first redeem pays")
		t.expect(handler(data).kind == "used", "same tick: honest 'used' verdict")
		t.expect(economy:balance(data, "B") == 250, "granted once")
		local saved = reload(data)
		t.expect(not handler(saved).ok and economy:balance(saved, "B") == 250, "reload: used")
	end)

	t.test("group reward: marked on the save before the grant, once per save", function()
		local spec, data = { currency = "B", amount = 100 }, {}
		t.expect(CodeDesk.claimGroup(spec, data, true).kind == "joined", "a member claims")
		t.expect(CodeDesk.claimGroup(spec, data, true).kind == "claimed", "second tap: claimed")
		t.expect(CodeDesk.claimGroup(spec, reload(data), true).kind == "claimed", "reload too")
	end)

	t.test("playtime gift: a slot pays once in a tick at the injected handler", function()
		local cfg = { playtime = { gifts = { { at = 2, reward = { amount = 10 } } } } }
		local now, paid = 0, 0
		local gifts = Gifts.new(cfg, Rules, {
			now = function()
				return now
			end,
			publish = noop,
			pay = function()
				paid += 1
				return true
			end,
		})
		local player = {}
		gifts.join(player)
		now = 120 -- slot 1 opens at 2 minutes
		t.expect(gifts.claim(player, 1) and not gifts.claim(player, 1), "second claim refused")
		t.expect(paid == 1, "pay ran once")
	end)

	t.test("daily streak: one pay a day, the gift hook once; a reload still refuses", function()
		local view = { data = { currencies = { B = 0 }, daily = { day = -1, streak = 0 } } }
		local economy, gifts = Economy.new({ "B" }), {}
		local live = LiveOps.new({
			config = { streak = { currency = "B", rewards = { 10 }, resetHour = 0 }, events = {} },
			saves = {
				get = function()
					return view.data
				end,
			},
			economy = economy,
			multipliers = {},
			store = { GetAsync = noop },
			clock = function()
				return 100 * DAY + 3600
			end, -- a fixed same-tick "now"
			claimed = function(_, data, streak) -- init.server's streak-gift hook (#888)
				local cfg = { streakGift = { day = 1, pet = "gale_moth" } }
				table.insert(gifts, Rules.grantStreakGift(cfg, inventory, data, streak))
			end,
		})
		t.expect((live.claim("p")), "day 1 claims")
		local ok, reason = live.claim("p")
		t.expect(not ok and reason == "already claimed today", `second claim: {reason}`)
		t.expect(economy:balance(view.data, "B") == 10 and #gifts == 1, "paid once, gift once")
		view.data = reload(view.data) -- a save + reload keeps daily.day
		ok = live.claim("p")
		t.expect(not ok and economy:balance(view.data, "B") == 10, "reload: still claimed")
		t.expect(
			Rules.grantStreakGift({ streakGift = { day = 1, pet = "x" } }, inventory, view.data, 7)
				== nil,
			"the streak gift marker survives"
		)
	end)

	t.test("quest picks claim once: daily picks and the Tempest steps", function()
		local spec = {
			daily = { picks = 1, pool = { { id = "q1", kind = "train", goal = 5, reward = {} } } },
			weekly = { picks = 1, pool = {} },
		}
		local data = {}
		Quests.refresh(data, spec :: any, 1, 0)
		Quests.progress(data, "train", 5)
		t.expect(Quests.claim(data, "q1") ~= nil, "a finished pick pays")
		t.expect(
			Quests.claim(data, "q1") == nil and Quests.claim(reload(data), "q1") == nil,
			"once, even after reload"
		)
		local cfg =
			{ event = { quests = { { id = "e1", kind = "raid", target = 1, reward = {} } } } }
		local held = {}
		EventQuests.progress(cfg, held, "raid", 1)
		t.expect(EventQuests.claim(cfg, held, "e1") ~= nil, "a finished step pays")
		t.expect(
			EventQuests.claim(cfg, held, "e1") == nil
				and EventQuests.claim(cfg, reload(held), "e1") == nil,
			"once, even after reload"
		)
	end)

	t.test("sky journey: a reached node pays once; the next is honestly not reached", function()
		local spec = { nodes = 2, step = 10, growth = 2, points = { train = 1 } }
		spec.rewards = { { currency = "B", amount = 5 } }
		local data = {}
		SkyJourney.earn(spec, data, "train", 15) -- node 1 at 10 points, node 2 at 30
		t.expect((SkyJourney.claim(spec, data)) == 1, "node 1 pays")
		local again, why = SkyJourney.claim(spec, data)
		t.expect(again == nil and why == "node 2 not reached", `second claim: {why}`)
		local saved = reload(data) -- the save keeps `claimed`; the next claim is node 2
		SkyJourney.earn(spec, saved, "train", 15)
		t.expect((SkyJourney.claim(spec, saved)) == 2, "a reload resumes at node 2")
	end)

	t.test("daily spin: the earned spin is spent before it pays, once", function()
		local prizes = { { name = "p", weight = 1, amount = 5 } }
		local data = {}
		DailySpin.play(data, 3, 60)
		t.expect(DailySpin.spin(data, 3, 60, prizes, math.random) ~= nil, "the earned spin rolls")
		t.expect(DailySpin.spin(data, 3, 60, prizes, math.random) == nil, "same tick: spent")
		t.expect(DailySpin.spin(reload(data), 3, 60, prizes, math.random) == nil, "reload: spent")
	end)

	t.test("receipts: the same purchase id grants once, and a reload still knows it", function()
		local economy = Economy.new({ "B" })
		local view = { data = { currencies = { B = 0 } } }
		local process = Receipts.new({
			products = { [101] = { amount = 50 } },
			getData = function()
				return view.data
			end,
			grant = function(_, d, product)
				return (
					economy:apply(
						"p",
						d,
						{ currency = "B", amount = product.amount, reason = "IAP" }
					)
				)
			end,
		})
		local receipt = { PurchaseId = "order-1", PlayerId = 1, ProductId = 101 }
		t.expect(process(receipt) == "PurchaseGranted", "first receipt grants")
		t.expect(
			process(receipt) == "PurchaseGranted" and economy:balance(view.data, "B") == 50,
			"a retry confirms, never re-grants"
		)
		view.data = reload(view.data)
		t.expect(
			process(receipt) == "PurchaseGranted" and economy:balance(view.data, "B") == 50,
			"reload: _purchases kept"
		)
	end)
end
