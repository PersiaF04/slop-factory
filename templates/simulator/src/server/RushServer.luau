-- Breeze Rush (#846): scores the round's server-confirmed gains, crowns the winner, pushes
-- the board over RushSync; the client renders the countdown, board and winner card. The
-- Rush runs only in the main place: the dune place (#1017) has its own loop, and a Rush
-- round there would push RushSync and a leaderboard column into a world with no race.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local Rush = require("./Rush")

local RushServer = {}

-- ctx: Config, rules, saves, players (the Players service), remotes (the Remotes folder).
-- Returns { earned, perkBoost, inDune, duneConfig }: earned feeds every server-confirmed
-- gain, perkBoost feeds EconomyServer's gain stack, and inDune/duneConfig decide whether
-- init runs the main game or hands the place to the Dune module.
function RushServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules

	local rushSync = Instance.new("RemoteEvent")
	rushSync.Name, rushSync.Parent = "RushSync", ctx.remotes
	local rushPerkBoost = Rules.rushEvent(Config).perk.boost
	local rush = Rush.new(Config, Rules, {
		save = function(player)
			return ctx.saves.get(player)
		end,
		players = function()
			return ctx.players:GetPlayers()
		end,
		publish = function(player, payload)
			rushSync:FireClient(player, payload)
			-- The round's score is a Rush column in the player list while it runs (Persia,
			-- 2026-12-26: the standard leaderboard, not a card over the character).
			local stats = player:FindFirstChild("leaderstats")
			local column = stats and stats:FindFirstChild("Rush")
			if stats and payload.on and not column then
				column = Instance.new("IntValue")
				column.Name, column.Parent = "Rush", stats
			elseif column and not payload.on then
				column:Destroy()
				column = nil
			end
			if column then
				column.Value = if payload.mine then payload.mine.total else 0
			end
		end,
		aura = function(winner, expires)
			winner:SetAttribute("RushAura", expires) -- every client sees the crown (#846)
		end,
	})
	local duneConfig = Rules.eventView(Config, "dune")
	local inDune = duneConfig ~= nil and game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")
	if not inDune then
		task.spawn(function()
			while true do
				rush.tick(os.time())
				task.wait(1)
			end
		end)
	end

	return {
		earned = rush.earned,
		perkBoost = rushPerkBoost,
		inDune = inDune,
		duneConfig = duneConfig,
	}
end

return RushServer
