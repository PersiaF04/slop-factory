-- Product hooks, passes and the paid-roll gate (#93, #888, #1184, #1566): Rules.actions
-- with the live wrappers init layers on (the raid revive's deck return, Extra Spin's
-- SpinLeft attribute push, Skip the Wait's storm skip), Monetization.start's pass store,
-- the pass perk/bonus/luck lookups and the RandomPolicy restricted-player gate.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local ProductsServer = {}

-- ctx: Config, rules, saves, economy, analytics, monetization (Framework.Monetization),
-- catalogue (Catalogue.new's result), RandomPolicy (the gate class), policyService,
-- spinBank, spinDay, incomeOf (the per-second cache; a live table), perkLuck,
-- and zero-arg getters raidLive/tutorials/storm for the apis built later in init.
-- Returns { passes, policy, eggIsPaid, perkOf, passBonus, luck }.
function ProductsServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local saves, economy, analytics = ctx.saves, ctx.economy, ctx.analytics
	local SpinBank, spinDay = ctx.spinBank, ctx.spinDay

	-- Product hooks that never yield: income is cached each second, the raid is set once
	-- built.
	local spinActions = Rules.actions(Config, spinDay, {
		income = function(player)
			return ctx.incomeOf[player] or Rules.OFFLINE.trainsPerSecond
		end,
		raidOn = function()
			local raid = ctx.raidLive()
			return raid ~= nil and raid.state(os.time()).phase == "on"
		end,
		-- Skip the Wait (#888): true once a storm takes it; false (no storm runs here, as in
		-- the AFK place) makes the handler refund instead.
		skipHurricane = function()
			local storm = ctx.storm()
			if storm then
				storm.skip(os.time())
			end
			return storm ~= nil
		end,
		pay = function(player, data, currency, amount)
			local delta = { currency = currency, amount = amount, reason = "IAP" }
			return (economy:apply(player, data, delta))
		end,
	})
	local grantRevive = spinActions.raidRevive
	spinActions.raidRevive = function(player: Player?, data: any, product: any)
		local tutorials = ctx.tutorials()
		if player and tutorials and not tutorials.done(player, "raid") then
			return spinActions.crate(player, data, { grant = { seconds = Rules.REVIVE_REFUND } })
		end
		local ok = grantRevive(player, data, product)
		local raid = ctx.raidLive()
		if ok and player and raid and raid.state(os.time()).phase == "on" then
			task.defer(raid.revive, player) -- back on the deck, counted in the raid again
		end
		return ok
	end
	-- The shared handler stays pure; the live SpinLeft attribute push is layered on here.
	local grantSpin = spinActions.extraSpin
	spinActions.extraSpin = function(player: Player?, data: any, _product: any)
		local ok = grantSpin(player, data, _product)
		if ok and player then
			player:SetAttribute(
				"SpinLeft",
				SpinBank.left(data, spinDay(), (Config.spin or {}).interval or SpinBank.INTERVAL)
			)
			player:SetAttribute("SpinBank", SpinBank.bank(data, spinDay()))
		end
		return ok
	end
	local passes = ctx.monetization.start({
		saves = saves,
		economy = economy,
		catalogue = ctx.catalogue,
		actions = spinActions,
		-- Store analytics (#1184): the Robux spent on each granted product or bought pass.
		onPurchase = function(player, entry)
			analytics.custom(player, "Purchase", entry.price or 0)
			analytics.onboarding(player, "FirstPurchase")
		end,
	})

	-- One pass perk the player owns, summed (Rules.passPerk; pending id 0 passes never count).
	local function perkOf(player: Player, key: string, value: any?): number
		return Rules.passPerk(Config, function(passId)
			return passes.owns(player, passId)
		end, key, value)
	end

	local function passBonus(player: Player): number
		return Rules.passBonus(Config, function(passId)
			return passes.owns(player, passId)
		end)
	end

	-- Paid random items (#93): restricted players can't hatch a paid egg, and anyone may buy
	-- a chosen pet directly at its average cost through hatching. Rolls use the boosted odds
	-- that the client's Odds UI shows (Luck attribute).
	local policy = ctx.RandomPolicy.new(function(player)
		return ctx.policyService:GetPolicyInfoForPlayerAsync(player)
	end)
	local function luck(player: Player): number
		return Rules.luck(Config, function(passId)
			return passes.owns(player, passId)
		end) + ctx.perkLuck(player)
	end

	return {
		passes = passes,
		policy = policy,
		eggIsPaid = Rules.isPaid(Config, Config.egg.currency),
		perkOf = perkOf,
		passBonus = passBonus,
		luck = luck,
	}
end

return ProductsServer
