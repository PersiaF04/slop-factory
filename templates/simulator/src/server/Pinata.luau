-- Storm Piñata (#888): the whole server clicks one storm cloud to burst it each round;
-- the burst rains Breeze orbs that touch-pay through the stacked gain path. The server
-- owns the clock, the hits and the payout; deps are injected so specs run under Lune.
local Pinata = {}

export type Deps = {
	players: () -> { Player },
	burst: (orbs: number) -> (), -- spawns the round's pickup orbs
	publish: ((player: Player, state: any) -> ())?, -- PinataSync push for the HUD
	session: any?, -- shared/MinigameSession: marks hitters "in a game" for the round
	record: ((player: Player, hits: number) -> any?)?, -- MinigameStats.record for the card
	send: ((player: Player, result: any) -> ())?, -- MinigameResult to that hitter
}

function Pinata.new(config: any, Rules: any, deps: Deps)
	local pi = Rules.minigames(config).pinata
	local self = {}
	local hits, window = 0, -1 -- hits reset each new window; a window bursts once
	local hitters: { Player } = {} -- who clicked this round, for the event's break pay
	local mine: { [Player]: number } = {} -- each hitter's own clicks, for the result card

	-- The burst's card (#1756 bug 5): each hitter's own clicks are the score. A window that
	-- shuts unburst has no result — the clicks already paid their hit bonus.
	local function results()
		if deps.record and deps.send then
			for _, player in hitters do
				local result = deps.record(player, mine[player] or 0)
				if result then
					deps.send(player, result)
				end
			end
		end
	end

	-- The round's over (burst, or the window shut): every hitter's mark drops — the
	-- guarded leave only clears a mark that's still ours (#1939).
	local function unmark()
		for _, hitter in hitters do
			if deps.session then
				deps.session.leave(hitter, "pinata")
			end
		end
	end

	local function round(at: number)
		local w = at // pi.every
		if w ~= window then
			unmark()
			window, hits, hitters, mine = w, 0, {}, {}
		end
	end

	function self.state(at: number): { [string]: any }
		local on, nextIn = Rules.pinata(config, at)
		return { on = on, hits = hits, left = math.max(0, pi.hits - hits), nextIn = nextIn }
	end

	-- One server-wide click; false outside the window or once the round is spent. The second
	-- result is true on the click that bursts it.
	function self.click(player: Player, at: number): (boolean, boolean)
		local on = Rules.pinata(config, at)
		if not on then
			return false, false
		end
		round(at)
		if hits >= pi.hits then
			return false, false
		end
		hits += 1
		mine[player] = (mine[player] or 0) + 1
		if not table.find(hitters, player) then
			table.insert(hitters, player)
			if deps.session then
				deps.session.enter(player, "pinata")
			end
		end
		if deps.publish then
			local state = self.state(at)
			for _, p in deps.players() do
				deps.publish(p, state)
			end
		end
		if hits >= pi.hits then
			unmark() -- the round's spent now, not at the next period's flip
			results()
			deps.burst(pi.orbs)
		end
		return true, hits >= pi.hits
	end

	-- Everyone who clicked this round, once each.
	function self.hitters(): { Player }
		return table.clone(hitters)
	end

	-- A 1-second server tick: republishes only when the clock flips the round, so the
	-- hits counter never goes stale while the map sits idle. The first tick past the
	-- window unmarks and forgets the round's hitters — their ~60 s session, not the
	-- period's 600 (#1920's check).
	function self.tick(at: number)
		local before = window
		round(at)
		if not Rules.pinata(config, at) and #hitters > 0 then
			unmark()
			hitters, mine = {}, {}
		end
		if deps.publish and window ~= before then
			for _, p in deps.players() do
				deps.publish(p, self.state(at))
			end
		end
	end
	return self
end

return Pinata
