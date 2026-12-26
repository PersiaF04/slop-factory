-- Breeze Rush (#846), the server half: `earned` counts each server-confirmed train-currency
-- gain while a round runs (spends never call it; offline earnings grant under the "Offline"
-- reason so they never reach here), `tick` opens and closes rounds on the server clock and
-- crowns the winner with an expiring perk on the save. `publish` pushes the state each
-- client renders `sync` payloads (see the HUD slice). `rules` is shared/Rules, passed in so
-- the module loads under Lune like World.luau (no `script` in required chunks).

local Rush = {}

function Rush.new(
	config: any,
	Rules: any,
	deps: {
		save: (any) -> any?,
		players: () -> { any },
		publish: (any, { any }) -> (),
		aura: ((any, number) -> ())?,
	}
)
	local event = Rules.rushEvent(config)
	local scores, running, lastPush = {}, false, 0

	-- The top three plus each player's own rank, pushed to that player.
	local function publish(now: number, won: any?)
		local on, left = Rules.rush(config, now)
		local ranked = Rules.rushBoard(scores)
		local top = {}
		for i = 1, math.min(3, #ranked) do
			local row = ranked[i]
			top[i] = { name = row.player.Name, total = row.total }
		end
		for _, player in deps.players() do
			local mine = nil
			for i, row in ranked do
				if row.player == player then
					mine = { rank = i, total = row.total }
					break
				end
			end
			deps.publish(player, {
				on = on,
				left = left,
				board = top,
				mine = mine,
				won = won,
				perk = Rules.rushPerk(deps.save(player), now),
			})
		end
		lastPush = now
	end

	local rush = {}

	-- One confirmed train-currency gain during a round; ignored outside the window.
	function rush.earned(player: any, amount: number, now: number)
		if running and amount > 0 then
			Rules.rushEarned(scores, player, amount, now)
		end
	end

	-- Round transitions on the server clock; the board republishes at most every 2 s.
	function rush.tick(now: number)
		local on = Rules.rush(config, now)
		if on and not running then
			running, scores = true, {}
			publish(now)
		elseif not on and running then
			running = false
			local winner = Rules.rushWinner(scores)
			local won = nil
			if winner then
				local save = deps.save(winner)
				if save then
					save.rushPerk = { name = event.perk.name, expires = now + event.perk.lasts }
					if deps.aura then
						deps.aura(winner, save.rushPerk.expires)
					end
				end
				won = { name = winner.Name, total = scores[winner].total }
			end
			publish(now, won)
			scores = {}
		elseif now - lastPush >= 2 then
			publish(now)
		end
	end

	return rush
end

return Rush
