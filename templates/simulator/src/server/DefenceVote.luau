--!strict
-- The run-start map vote (#1893 L5's server half): a 15 s window over the board list.
-- One pick per player — a re-pick moves the tally — and when the window closes the
-- most-voted board wins; ties, nobody voting included, go to the least-recently
-- played map so the boards rotate on their own. Shared modules live in
-- ReplicatedStorage.Simulator in Roblox; Lune specs load source.
local DefenceVote = {}

DefenceVote.SECONDS = 15

-- `maps` is DefenceMaps (injected so specs can fake the list): { ORDER, MAPS }.
-- `now` is a clock — os.clock in the server, a fake in specs.
function DefenceVote.new(maps: any, now: () -> number)
	local picks: { [any]: string } = {}
	local opened = now()
	local api = {}

	function api.left(): number
		return math.max(0, DefenceVote.SECONDS - (now() - opened))
	end

	function api.open(): boolean
		return api.left() > 0
	end

	function api.cast(player: any, id: string): boolean
		if not api.open() or not maps.MAPS[id] then
			return false
		end
		picks[player] = id
		return true
	end

	function api.tally(): { [string]: number }
		local votes: { [string]: number } = {}
		for _, id in picks do
			votes[id] = (votes[id] or 0) + 1
		end
		return votes
	end

	-- Most votes wins. `played` counts the run each board last hosted (absent = never
	-- played, the oldest possible); a tie takes the board with the smallest count and
	-- ORDER breaks any further tie.
	function api.winner(played: { [string]: number }): string
		local votes = api.tally()
		local best, bestVotes, bestPlayed = maps.ORDER[1], -1, math.huge
		for _, id in maps.ORDER do
			local v, p = votes[id] or 0, played[id] or 0
			if v > bestVotes or (v == bestVotes and p < bestPlayed) then
				best, bestVotes, bestPlayed = id, v, p
			end
		end
		return best
	end

	-- The DefenceSync payload the vote card renders: live counts, my pick, seconds left.
	function api.stateFor(player: any): any
		return { votes = api.tally(), mine = picks[player], left = math.ceil(api.left()) }
	end

	return api
end

return DefenceVote
