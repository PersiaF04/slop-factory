-- Gust Catch (#888): `stars` stars rain for `window` seconds each `every`; a caught star pays
-- `pay` un-multiplied trains through the stacked gain path. The server owns the clock, the
-- per-player counts and the window's total (it feeds the leaderboard); deps are injected so
-- specs run under Lune.
local Catch = {}

export type Deps = {
	open: (stars: number) -> (), -- spawns the window's falling stars
	sweep: () -> (), -- removes whatever stars survive the window
	pay: (player: Player) -> (), -- pays one caught star through gainOf
	finish: (caught: { [Player]: number }) -> (), -- window totals for the leaderboard
	publish: ((player: Player, state: any) -> ())?, -- CatchSync push for the HUD
	record: ((player: Player, count: number) -> any?)?, -- MinigameStats.record for the card
	send: ((player: Player, result: any) -> ())?, -- MinigameResult to that catcher
}

function Catch.new(config: any, Rules: any, deps: Deps)
	local gust = Rules.minigames(config).gust
	local self = {}
	local caught: { [Player]: number } = {}
	local taken: { [any]: boolean } = {}
	local window = -1 -- a window opens once and never re-opens

	local function round(at: number): boolean
		local on = Rules.gustCatch(config, at)
		local w = at // gust.every
		if on and w ~= window then
			window = w
			caught, taken = {}, {}
			deps.open(gust.stars)
		end
		return on
	end

	-- One star touched: the first character to reach it owns it. False outside the window
	-- or on a star already caught this round.
	function self.collect(player: Player, star: any, at: number): boolean
		if not round(at) or taken[star] then
			return false
		end
		taken[star] = true
		caught[player] = (caught[player] or 0) + 1
		deps.pay(player)
		if deps.publish then
			deps.publish(player, self.state(player, at))
		end
		return true
	end

	function self.state(player: Player, at: number): { [string]: any }
		local on, nextIn = Rules.gustCatch(config, at)
		return {
			on = on,
			count = caught[player] or 0,
			left = math.max(0, gust.window - at % gust.every),
			nextIn = nextIn,
		}
	end

	-- A 1-second server tick: opens the window when the clock flips in and hands the per-player
	-- totals to the leaderboard when it flips out. Every catcher's haul ends on the shared
	-- result card (#1756 bug 5).
	function self.tick(at: number)
		local was = window
		if not round(at) and was ~= -1 then
			local totals = caught
			caught, taken, window = {}, {}, -1
			deps.sweep()
			deps.finish(totals)
			if deps.record and deps.send then
				for player, count in totals do
					local result = count > 0 and deps.record(player, count)
					if result then
						deps.send(player, result)
					end
				end
			end
		end
	end
	-- A player leaving mid-window still banks their count on the leaderboard.
	function self.leave(player: Player)
		if (caught[player] or 0) > 0 then
			deps.finish({ [player] = caught[player] })
		end
		caught[player] = nil
	end
	return self
end

return Catch
