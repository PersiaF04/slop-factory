-- Gust Riding (#852, spec train.gust): hold to pull the string, release as a gust passes.
-- The seed is published so clients draw the same gusts; pulls are judged on the server's
-- clock. A paid pull pays mult Train taps; a perfect one may drop a Workshop part.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
-- Shared rules live in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local Gust = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Gust)
	else require("../shared/Gust")

local GustServer = {}

-- ctx: Config, remote (the guarded intent helper), tapTrain (pays the pull's taps),
-- dropPart (WorkshopServer's part drop). Returns { leave } for PlayerRemoving.
function GustServer.start(ctx: any)
	local Config, remote = ctx.Config, ctx.remote
	local tapTrain, dropPart = ctx.tapTrain, ctx.dropPart

	local pulls: { [Player]: typeof(Gust.new()) } = {}
	if Config.train.gust then
		local seed = Random.new():NextInteger(1, 1000000)
		workspace:SetAttribute("GustSeed", seed)
		remote("PullStart", {}, function(player)
			pulls[player] = pulls[player] or Gust.new()
			Gust.hold(pulls[player], workspace:GetServerTimeNow())
		end)
		remote("PullRelease", {}, function(player, data)
			local pull =
				Gust.release(pulls[player] or Gust.new(), workspace:GetServerTimeNow(), seed)
			if pull.pays then
				player:SetAttribute("GustCombo", pull.combo)
				player:SetAttribute("GustMult", pull.mult) -- the client's Perfect burst reads this
				tapTrain(player, data, pull.mult)
			end
			if pull.perfect then
				dropPart(player, data)
			end
		end)
	end

	return {
		leave = function(player: Player)
			pulls[player] = nil
		end,
	}
end

return GustServer
