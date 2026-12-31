-- The Sovereign's Sky-Fortress raid (#981): on the hourly `Rules.raid` clock the whole server
-- taps energy shields down before time runs out. The server owns the clock, the taps and
-- every payout; deps are injected so specs run under Lune.
local Raid = {}

export type Deps = {
	players: () -> { Player },
	pay: (player: Player, currency: string, amount: number) -> (), -- through the economy
	income: (player: Player) -> number, -- the player's own Breeze per second
	placeId: number?, -- the Dev place keeps the event always on
	canDive: ((player: Player) -> boolean)?, -- flies the owned Hammer; default false
	spawn: ((count: number) -> ())?, -- builds the raid's shields
	broke: ((index: number, helpers: { Player }) -> ())?,
	ended: ((won: boolean, joined: { Player }, dealt: { [Player]: number }) -> ())?, -- damage each
	publish: ((player: Player, state: any) -> ())?, -- RaidSync push for the HUD
	joinedRaid: ((player: Player) -> ())?, -- a player's first tap this raid (analytics)
	session: any?, -- shared/MinigameSession: marks the joined "in a game" while the raid runs
}

Raid.PARTY = 4 -- the HUD's party list: the top four by taps (client RaidHud.PARTY)

function Raid.new(config: any, Rules: any, deps: Deps)
	local spec: any = config
	local raid, currency, self = spec.event.raid, spec.event.currency, {}
	local window, live, lastPhase = -1, false, "" -- live: this hour's raid is not won or lost
	local shields: { { taps: number, helpers: { [Player]: boolean } } } = {}
	local joined: { [Player]: boolean }, broken = {}, 0
	-- #1189: each player's taps this raid, its result once over, and a dirty mark so taps
	-- reach the HUD batched, at most one RaidSync a second (sent marks the last second).
	local taps: { [Player]: number }, result: string?, dirty, sent = {}, nil, false, -1

	function self.state(at: number): { [string]: any }
		local phase, secs = Rules.raid(config, at)
		local eventOn = Rules.event(config, at, deps.placeId)
		if eventOn and phase == "warn" then -- never warn for a raid the end timestamp cancels
			eventOn = Rules.event(config, at + secs, deps.placeId)
		end
		phase = if eventOn then phase else "off"
		-- The end card's word, until the next raid's warning.
		local shown = if phase == "warn" then nil else result
		return {
			phase = phase,
			left = secs,
			shields = #shields - broken,
			total = #shields,
			result = shown,
		}
	end

	-- Who tapped most, best first (ties by name, so the order holds still between syncs).
	local function ranked(): { Player }
		local list = {}
		for p in taps do
			table.insert(list, p)
		end
		table.sort(list, function(a, b)
			return if taps[a] ~= taps[b] then taps[a] > taps[b] else a.Name < b.Name
		end)
		return list
	end

	-- One RaidSync each: the shared state, the top of the party and the player's own rank.
	local function send(players: { Player }, at: number)
		local push = deps.publish
		if not push then
			return
		end
		local state, list, top = self.state(at), ranked(), {}
		for i = 1, math.min(Raid.PARTY, #list) do
			local p = list[i] :: any
			top[i] = { name = p.DisplayName or p.Name, taps = taps[list[i]] }
		end
		state.party = top
		for _, p in players do
			local rank = table.find(list, p)
			local mine = table.clone(state)
			mine.me = if rank then { rank = rank, taps = taps[p] } else nil
			push(p, mine)
		end
	end

	local function publish(at: number)
		dirty, sent = false, at
		send(deps.players(), at)
	end

	-- A player who left drops off the party list (the win already skips them: no save).
	function self.forget(player: Player)
		taps[player], dirty = nil, true
		if deps.session then
			deps.session.leave(player, "raid")
		end
	end

	-- A RaidSync for one player now (a late joiner sees the raid that is running).
	function self.sync(player: Player, at: number)
		send({ player }, at)
	end

	local function finish(won: boolean)
		live, result, dirty = false, if won then "won" else "lost", true
		local list = {}
		for p in joined do
			table.insert(list, p)
			if deps.session then
				deps.session.leave(p, "raid")
			end
			if won then
				deps.pay(p, currency, raid.win)
				deps.pay(p, config.train.currency, deps.income(p) * 60 * raid.winMinutes)
			end
		end
		if deps.ended then
			deps.ended(won, list, taps)
		end
	end

	-- A 1-second server tick: opens a raid when the clock turns "on", ends a lost one when
	-- it runs out, and republishes on every phase flip.
	function self.tick(at: number)
		local phase = self.state(at).phase
		if phase == "on" and at // raid.every ~= window then
			window, live, joined, shields, broken = at // raid.every, true, {}, {}, 0
			taps, result = {}, nil
			for _ = 1, Rules.raidShields(config, #deps.players()) do
				table.insert(shields, { taps = 0, helpers = {} })
			end
			if deps.spawn then
				deps.spawn(#shields)
			end
		elseif phase ~= "on" and live then
			finish(false)
		end
		if phase ~= lastPhase or (dirty and at > sent) then
			lastPhase = phase
			publish(at)
		end
	end

	-- Raid Revive: counts the player in this live raid again (the win pays them); false when
	-- no raid is live. The server moves them back onto the deck.
	function self.rejoin(player: Player): boolean
		if live then
			joined[player] = true
			if deps.session then
				deps.session.enter(player, "raid")
			end
		end
		return live
	end

	-- One tap on shield `index` from a player on its pad; a Hammer dive counts as
	-- `raid.dive` taps. False when no raid is live or that shield is already down.
	function self.tap(player: Player, index: number, dive: boolean?, at: number): boolean
		self.tick(at)
		local shield = shields[index]
		if not live or not shield or shield.taps >= raid.taps then
			return false
		end
		if not joined[player] then
			joined[player] = true
			if deps.session then
				deps.session.enter(player, "raid")
			end
			deps.pay(player, currency, raid.join)
			if deps.joinedRaid then
				deps.joinedRaid(player)
			end
		end
		local hammer = dive and deps.canDive and deps.canDive(player)
		local before = shield.taps
		shield.taps = math.min(raid.taps, shield.taps + (if hammer then raid.dive else 1))
		shield.helpers[player] = true
		-- Contribution is the damage dealt, so a Hammer dive counts for what it hit.
		taps[player], dirty = (taps[player] or 0) + shield.taps - before, true
		if shield.taps >= raid.taps then
			broken += 1
			local helpers = {}
			for p in shield.helpers do
				table.insert(helpers, p)
				deps.pay(p, currency, raid.perShield)
			end
			if deps.broke then
				deps.broke(index, helpers)
			end
			if broken == #shields then
				finish(true)
			end
		end
		self.tick(at) -- publishes the batch when this second has not sent one yet
		return true
	end
	return self
end

return Raid
