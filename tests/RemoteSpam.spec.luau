-- RemoteSpam (#1756): every reward-bearing server handler fired 100x in one tick, as a
-- spammed remote delivers it: no handler errors, the grant lands at most the legitimate
-- once, no balance goes negative, one session stays one.
-- Skipped, with reason: telemetry/navigation grant nothing (StackTap, PadNav, MiniMapShown,
-- MapOpen, InvitePrompt, CodesFunnel, HatchSeen, CutsceneDone, KiteLockerOpen, SkipTour,
-- AtlasHello); movement/equip flip flags only (EnterZone, MapFly, Warp, Equip, FlyKite,
-- EquipEventKite); in-session taps (TangleTap, DiveFlare, MinigameCatch, RaceBoost) are
-- judged on live position and pay through the settle paths spammed here; PinataClick only
-- counts toward a shared burst (the orbs pay on pickup); TradeAsk/TradeCancel and PullStart/
-- PullRelease carry no grant of their own. RedeemCode's RemoteFunction handler is an inline
-- init.server closure whose grant is Rules.redeem (spammed below) behind a CODE_ATTEMPTS
-- limiter, so of the game's two RemoteFunctions only ClaimGroupReward's mounted handler is
-- fired directly; TradeConfirm's swap dedupe and crash journal are covered by Trades.spec.
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local Collectibles = require("../packages/framework/src/Collectibles")
local Economy = require("../packages/framework/src/Economy")
local Gifts = require("../templates/simulator/src/server/Gifts")
local GroupReward = require("../templates/simulator/src/server/GroupReward")
local Inventory = require("../packages/framework/src/Inventory")
local MinigameHub = require("../templates/simulator/src/server/MinigameHub")
local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")
local MinigameStats = require("../templates/simulator/src/shared/MinigameStats")
local Quests = require("../packages/framework/src/Quests")
local RateLimit = require("../packages/framework/src/RateLimit")
local Rebirth = require("../packages/framework/src/Rebirth")
local Receipts = require("../packages/framework/src/Receipts")
local Rings = require("../templates/simulator/src/server/Rings")
local Rules = require("../templates/simulator/src/shared/Rules")
local SkyRings = require("../templates/simulator/src/shared/SkyRings")
local Trades = require("../packages/framework/src/Trades")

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

	t.test("ClaimGroupReward's RemoteFunction pays a member once, replies always shaped", function()
		local made, data = {}, { currencies = { Gems = 0 } }
		local p = player(21)
		p.IsInGroup = function()
			return true
		end
		GroupReward.mount({
			spec = { currency = "Gems", amount = 25 },
			groupId = 77,
			desk = CodeDesk,
			Instance = {
				new = function(class)
					made.class = class
					return made
				end,
			},
			groups = {
				GetGroupsAsync = function()
					error("IsInGroup answered", 0) -- unreachable: the member check said yes
				end,
			},
			data = function()
				return data
			end,
			economy = Economy.new({ "Gems" }),
			analytics = { custom = function() end, economy = function() end },
			RateLimit = RateLimit,
			wait = function() end,
		})
		t.expect(made.class == "RemoteFunction" and made.Name == "ClaimGroupReward", "mounted")
		local kinds = {}
		local shaped, errs = spam(FIRES, function()
			local reply = made.OnServerInvoke(p)
			local sane = type(reply) == "table"
				and type(reply.ok) == "boolean"
				and type(reply.kind) == "string"
			if sane then
				kinds[reply.kind] = (kinds[reply.kind] or 0) + 1
			end
			return sane
		end)
		t.expect(errs == 0 and shaped == FIRES, "every reply is { ok, kind, ... }")
		-- joined once, "claimed" while the burst lasts, then "slow": never a second grant.
		t.expect(
			kinds.joined == 1 and (kinds.claimed or 0) + (kinds.slow or 0) == FIRES - 1,
			`kinds joined={kinds.joined} claimed={kinds.claimed} slow={kinds.slow}`
		)
		t.expect(
			data.currencies.Gems == 25 and data.groupClaimed == true,
			"the reward landed exactly once"
		)
	end)

	-- A hub rig like the GoMinigame test's, counting Again fires, grants and result pushes.
	local function rig()
		local counts = { again = 0, paid = 0, results = 0 }
		local save = { minigames = {} }
		local hub = MinigameHub.new({
			session = MinigameSession,
			stats = MinigameStats,
			data = function()
				return save
			end,
			push = function(_, kind)
				if kind == "result" then
					counts.results += 1
				end
			end,
			pay = function()
				counts.paid += 1
			end,
			now = function()
				return 0
			end,
		})
		hub.register("rings", {
			again = function()
				counts.again += 1
			end,
		})
		return hub, counts, save
	end

	t.test("MinigameIntent spam mid-run is dead: no again, no leave, no pay", function()
		local hub, counts = rig()
		local p = player(23)
		hub.begin(p, "rings")
		-- intro, countdown and play: the card isn't up, so every intent is dead,
		-- including a spammed leave and junk strings.
		for _, phase in { "intro", "countdown", "play" } do
			hub.phase(p, "rings", phase)
			for _, what in { "again", "leave", "Again", "", " again" } do
				spam(20, hub.intent, p, what)
			end
		end
		t.expect(
			counts.again == 0 and counts.paid == 0 and counts.results == 0,
			`fired again={counts.again} paid={counts.paid}`
		)
		t.expect(
			hub.current(p) == "play" and MinigameSession.active(p) == "rings",
			"phase and session intact"
		)
	end)

	t.test("finish/again spam at the card boundary pays once per completed run", function()
		local hub, counts, save = rig()
		local p = player(29)
		hub.begin(p, "rings")
		local run = { score = 5, rewards = { { currency = "Breeze", amount = 1 } } }
		-- A finish during intro is still a completed run: it pays and cards once;
		-- a re-fired finish on the result must not re-pay; double-again fires once.
		t.expect(hub.finish(p, "rings", run) ~= nil and counts.paid == 1, "the finish lands")
		t.expect(hub.finish(p, "rings", run) == nil and counts.paid == 1, "no re-pay")
		hub.intent(p, "again")
		hub.intent(p, "again")
		t.expect(counts.again == 1 and hub.current(p) == "intro", "double-again fires once")
		t.expect(hub.finish(p, "dive", run) == nil, "a foreign id never pays")
		-- 100x interleaved finish, finish, again: a carded finish rejects, each again
		-- arms exactly one more run and the next finish pays it — never two for one.
		for i = 1, FIRES do
			if i % 3 == 0 then
				hub.intent(p, "again")
			else
				hub.finish(p, "rings", run)
			end
		end
		local plays = save.minigames.rings.plays
		t.expect(
			counts.paid == plays and counts.results == plays,
			`paid={counts.paid} plays={plays} results={counts.results}`
		)
		t.expect(
			counts.paid == counts.again + 1,
			`no grant without an armed run (paid={counts.paid} again={counts.again})`
		)
		t.expect(MinigameSession.active(p) == "rings", "the session was never corrupted")
	end)

	t.test("TradeConfirm spam swaps once; confirms past the swap are dead", function()
		local collection = Collectibles.new({
			rarities = { { name = "Common", weight = 1 } },
			collectibles = {
				{ id = "pup", name = "Pup", rarity = "Common", value = 1 },
				{ id = "owl", name = "Owl", rarity = "Common", value = 1 },
			},
		})
		local inventory = Inventory.new({ collection = collection, capacity = 3, slots = 1 })
		local saves = { a = {}, b = {} }
		local trades = Trades.new({
			inventory = inventory,
			getData = function(p)
				return saves[p]
			end,
		})
		local pup, owl = inventory:add(saves.a, "pup"), inventory:add(saves.b, "owl")
		local trade = trades.open("a", "b")
		trades.offer(trade, "a", { pup })
		trades.offer(trade, "b", { owl })
		-- 100x alternating confirms: one player's alone never swap; once both land the
		-- trade closes, so every later confirm is refused — and no second swap can run.
		local i = 0
		local _, errs = spam(FIRES, function()
			i += 1
			trades.confirm(trade, if i % 2 == 0 then "a" else "b")
			return true
		end)
		local function count(data, id)
			local n = 0
			for _, item in data.inventory or {} do
				n += if item.id == id then 1 else 0
			end
			return n
		end
		local once = count(saves.a, "owl") == 1
			and count(saves.b, "pup") == 1
			and count(saves.a, "pup") == 0
			and count(saves.b, "owl") == 0
		t.expect(errs == 0 and once, "the swap ran exactly once")
	end)
end
