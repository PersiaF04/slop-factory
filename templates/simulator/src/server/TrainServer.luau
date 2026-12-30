-- Train taps (#723): each tap extends the combo streak on the server's clock (the daily
-- spin's combo reads the same table), the Best Combo board hears it, and the tap pays
-- through init's gain/economy path. A Gust Riding pull calls tap with a `taps` worth.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local TrainServer = {}

-- ctx: remote (the guarded intent helper), rules, train (init's gain/pay function),
-- onboarding, hub (zero-arg getter for the lazily-built hub leaderboards).
-- Returns { tap, combo, leave }.
function TrainServer.start(ctx: any)
	local remote, Rules = ctx.remote, ctx.rules

	local combos: { [Player]: { level: number, at: number } } = {}
	-- A hands-on Train: a tap, or a Gust Riding pull worth `taps` of them.
	local function tapTrain(player: Player, data: any, taps: number?)
		local now, last = os.clock(), combos[player]
		local level = Rules.combo(last and last.level, last and last.at, now)
		combos[player] = { level = level, at = now }
		player:SetAttribute("Combo", level)
		local hub = ctx.hub()
		if hub then -- Best Combo: the streak on the server's clock
			hub.tapped(player, data, now)
		end
		ctx.train(player, data, level, taps)
		ctx.onboarding.did(player, "Train")
	end
	remote("Train", {}, function(player, data)
		tapTrain(player, data)
	end)

	return {
		tap = tapTrain,
		combo = function(player: Player)
			return combos[player]
		end,
		leave = function(player: Player)
			combos[player] = nil
		end,
	}
end

return TrainServer
