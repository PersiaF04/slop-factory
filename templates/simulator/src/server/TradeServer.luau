-- Pet trading's server wiring (#93, #583, #1566): the four Trade intents, the per-player
-- PolicyService lookup for paid-item trading, the TradeSync pushes and the trade journal's
-- persist wait. Moved out of init.server.luau, which sits at Luau's 200-local-register
-- ceiling (#1756).
-- ctx: Config, rules, trades (Trades module), validate, remote (the guarded intent helper),
-- remotes, players, policy (PolicyService), eggIsPaid, inventory, inventorySync, saves.
local TradeServer = {}

function TradeServer.start(ctx: any)
	local Config, Rules, Trades = ctx.Config, ctx.rules, ctx.trades
	local remote, saves = ctx.remote, ctx.saves

	-- A failed lookup counts as not allowed and is retried next time.
	local paidTrading: { [Player]: boolean } = {}
	local function tradingAllowed(player: Player): boolean
		if paidTrading[player] == nil then
			local ok, info = pcall(ctx.policy.GetPolicyInfoForPlayerAsync, ctx.policy, player)
			if not ok then
				return false
			end
			paidTrading[player] = info.IsPaidItemTradingAllowed == true
		end
		return paidTrading[player]
	end
	-- Pet trading: two players tap Trade near each other, offer up to Rules.TRADE.size
	-- unequipped pets, then both confirm. Trades re-checks ownership and fairness at the
	-- swap (no dupes).
	local trades = Trades.new({
		inventory = ctx.inventory,
		paidTradingAllowed = tradingAllowed,
		getData = saves.get,
		-- Trade journal (#583): the swap waits until both saves hold its record.
		persist = function(a, b)
			for _, player in { a, b } do
				saves.awaitSaved(player, function(saved)
					return next(saved.pendingTrades or {}) ~= nil
				end, 10)
			end
		end,
		maxValueRatio = Rules.TRADE.maxValueRatio,
	})
	local asked: { [Player]: Player } = {}
	local tradeOf: { [Player]: any } = {}
	local tradeSync = Instance.new("RemoteEvent")
	tradeSync.Name = "TradeSync"
	tradeSync.Parent = ctx.remotes
	local function syncTrade(trade: any, open: boolean)
		for index, player in trade.players do
			local other = trade.players[3 - index]
			tradeOf[player] = if open then trade else nil
			local view = open and Rules.tradeView(Config, trade, player, other, saves.get(other))
			tradeSync:FireClient(player, view or nil)
			local data = saves.get(player)
			if data then
				ctx.inventorySync:FireClient(player, data.inventory)
			end
		end
	end

	remote("TradeAsk", { "integer(1,9007199254740992)" }, function(player, _, userId)
		local other = ctx.players:GetPlayerByUserId(userId)
		local trade = other
			and saves.get(other)
			and Rules.canTrade(ctx.eggIsPaid, tradingAllowed, player, other)
			and Trades.ask(asked, player, other)
			and trades.open(player, other)
		if trade then
			syncTrade(trade, true)
		end
	end)
	remote(
		"TradeOffer",
		{ ctx.validate.list(ctx.validate.string(16), Rules.TRADE.size) },
		function(player, _, uids)
			local trade = tradeOf[player]
			if trade and trades.offer(trade, player, uids) then
				syncTrade(trade, true)
			end
		end
	)
	remote("TradeConfirm", {}, function(player)
		local trade = tradeOf[player]
		if trade then
			trades.confirm(trade, player)
			local both = trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]]
			syncTrade(trade, not both)
		end
	end)
	remote("TradeCancel", {}, function(player)
		local trade = tradeOf[player]
		if trade then
			trades.close(trade)
			syncTrade(trade, false)
		end
	end)

	local api = {}
	-- A pet in an open trade is never let go (a hatch's swap, an equip, a fuse...).
	api.escrowed = trades.escrowed
	-- A trade a crash cut short finishes the same on both sides (#583).
	function api.recover(data: any)
		Trades.recover(ctx.inventory, data)
	end
	-- PlayerRemoving: close the open trade and drop the per-player caches.
	function api.leave(player: Player)
		local trade = tradeOf[player]
		if trade then
			trades.close(trade)
			syncTrade(trade, false)
		end
		paidTrading[player] = nil
		for asker, target in asked do
			if asker == player or target == player then
				asked[asker] = nil
			end
		end
	end
	return api
end

return TradeServer
