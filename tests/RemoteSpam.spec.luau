-- RemoteSpam (#1756): every reward-bearing server handler fired 100x in one tick, as a
-- spammed remote delivers it: no handler errors, the grant lands at most the legitimate
-- once, no balance goes negative, one session stays one.
-- Skipped, with reason: telemetry/navigation grant nothing (StackTap, PadNav, MiniMapShown,
-- MapOpen, InvitePrompt, CodesFunnel, HatchSeen, CutsceneDone, KiteLockerOpen, SkipTour,
-- AtlasHello); movement/equip flip flags only (EnterZone, MapFly, Warp, Equip, FlyKite,
-- EquipEventKite); in-session taps (TangleTap, DiveFlare, MinigameCatch, RaceBoost) are
-- judged on live position and pay through the settle paths spammed here; PinataClick only
-- counts toward a shared burst (the orbs pay on pickup); TradeAsk/TradeCancel, PullStart/
-- PullRelease and MinigameIntent's again/leave carry no grant of their own, and TradeConfirm's
-- swap dedupe and crash journal are covered by Trades.spec.
local Economy = require("../packages/framework/src/Economy")
local Gifts = require("../templates/simulator/src/server/Gifts")
local MinigameHub = require("../templates/simulator/src/server/MinigameHub")
local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")
local MinigameStats = require("../templates/simulator/src/shared/MinigameStats")
local Quests = require("../packages/framework/src/Quests")
local Rebirth = require("../packages/framework/src/Rebirth")
local Receipts = require("../packages/framework/src/Receipts")
local Rings = require("../templates/simulator/src/server/Rings")
local Rules = require("../templates/simulator/src/shared/Rules")
local SkyRings = require("../templates/simulator/src/shared/SkyRings")

local FIRES, MON = 100, 1798416000 -- fires per case; a Monday, the Quests fixture boundary
local function pool(id: string)
	return { { id = id, kind = "earn", goal = 10, reward = { amount = 5 } } }
end
local QUEST_SPEC =
	{ daily = { picks = 1, pool = pool("d1") }, weekly = { picks = 1, pool = pool("w1") } }
local GIFT = { playtime = { gifts = { { at = 2, reward = {} } } } }

-- Fires `fn(...)` `n` times; returns the truthy-result count and the thrown-error count.
local function spam(n: number, fn: (...any) -> any, ...): (number, number)
	local ok, errs = 0, 0
	for _ = 1, n do
		local fine, result = pcall(fn, ...)
		ok += if fine and result then 1 else 0
		errs += if fine then 0 else 1
	end
	return ok, errs
end

-- The attribute-backed player fake MinigameSession rides, as in MinigameHub.spec.
local function player(userId: number)
	local attrs = {}
	local p = { UserId = userId }
	function p.GetAttribute(_, k)
		return attrs[k]
	end
	function p.SetAttribute(_, k, v)
		attrs[k] = v
	end
	return p
end

return function(t)
	t.test("a dev product receipt grants exactly once (#3)", function()
		local data, grants = { coins = 0 }, 0
		local process = Receipts.new({
			products = { [1] = { coins = 10 } },
			getData = function()
				return data
			end,
			grant = function(_, d, product)
				grants += 1
				d.coins += product.coins
				return true
			end,
		})
		local _, errs = spam(FIRES, process, { PurchaseId = "p1", PlayerId = 1, ProductId = 1 })
		t.expect(errs == 0 and grants == 1 and data.coins == 10, `grants={grants}`)
	end)

	t.test("ClaimQuest pays a finished pick once", function()
		local data = {}
		local pick = Quests.refresh(data, QUEST_SPEC, 7, MON).daily.picks[1]
		Quests.progress(data, pick.kind, pick.goal)
		local paid, errs = spam(FIRES, Quests.claim, data, pick.id)
		t.expect(errs == 0 and paid == 1, `paid={paid}`)
	end)

	t.test("a redeem code pays once per save", function()
		local config = { codes = { { code = "LIFTOFF", reward = {} } } }
		local data = { redeemed = {} }
		local paid, errs = spam(FIRES, function()
			return Rules.redeem(config, data, "liftoff", 50).ok
		end)
		t.expect(errs == 0 and paid == 1 and data.redeemed.LIFTOFF == true, `paid={paid}`)
	end)

	t.test("ClaimGift pays an open slot once", function()
		local now, paid, p = 0, 0, {}
		local gifts = Gifts.new(GIFT, Rules, {
			now = function()
				return now
			end,
			publish = function() end,
			pay = function()
				paid += 1
				return true
			end,
		})
		gifts.join(p)
		now = 120 -- slot 1's two minutes are up
		local _, errs = spam(FIRES, gifts.claim, p, 1)
		t.expect(errs == 0 and paid == 1, `paid={paid}`)
	end)

	t.test("GoMinigame spam keeps one session; a spammed finish pays once", function()
		local paid, save = 0, { minigames = {} }
		local hub = MinigameHub.new({
			session = MinigameSession,
			stats = MinigameStats,
			data = function()
				return save
			end,
			push = function() end,
			pay = function()
				paid += 1
			end,
			now = function()
				return 0
			end,
		})
		hub.register("rings", { stars = { 10, 20, 30 } })
		local p = player(7)
		local _, joinErrs = spam(FIRES, hub.begin, p, "rings") -- same-id rejoin: idempotent
		t.expect(joinErrs == 0 and MinigameSession.active(p) == "rings", "one session")
		t.expect(not hub.begin(p, "dive"), "a different run still refuses")
		local run = { score = 5, rewards = { { currency = "Breeze", amount = 10 } } }
		local finished, errs = spam(FIRES, hub.finish, p, "rings", run)
		t.expect(errs == 0 and finished == 1 and paid == 1, `paid={paid}`)
		t.expect(save.minigames.rings.plays == 1, "one recorded run")
	end)

	t.test("PassRing on the last ring pays the shower once", function()
		local spec = { every = 60, open = 20, count = 2, radius = 8, pay = 10, full = 2, rare = 1 }
		local anchor, paid, where = { x = 100, y = 0, z = -50 }, 0, {}
		local rings = Rings.new(spec, 7, SkyRings, {
			anchor = function()
				return anchor
			end,
			at = function(p)
				return where[p]
			end,
			gain = function()
				return 1
			end,
			pay = function()
				paid += 1
				return {}
			end,
			roll = function()
				return 0.9
			end,
		})
		local ana = { Name = "ana" }
		local function stand(i: number) -- under ring `i` of the open trail, within kite reach
			local s = SkyRings.spot(spec, anchor, 1, i, 7)
			where[ana] = { x = s.x, y = s.y - SkyRings.SKY.reach, z = s.z }
		end
		stand(1)
		t.expect(rings.pass(ana, 61, 1), "ring 1 counts")
		stand(2)
		local _, errs = spam(FIRES, rings.pass, ana, 61, spec.count)
		t.expect(errs == 0 and paid == 1, `paid={paid}`)
	end)

	t.test("Rebirth and spend spam can never drive a balance negative", function()
		local economy, data = Economy.new({ "Coins" }), { currencies = { Coins = 1200 } }
		local config = { currency = "Coins", baseCost = 1000, growth = 1.5, reset = { "Coins" } }
		local paid, errs = spam(FIRES, Rebirth.perform, config, economy, "p", data)
		t.expect(errs == 0 and paid == 1 and data.rebirths == 1, `rebirths={data.rebirths}`)
		local delta = { { currency = "Coins", amount = -50, reason = "x" } }
		local ok, over = spam(FIRES, Economy.applyAll, economy, "p", data, delta)
		t.expect(over == 0 and ok == 0 and data.currencies.Coins == 0, "floor at 0")
	end)
end
