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
	ended: ((won: boolean, joined: { Player }) -> ())?,
	publish: ((player: Player, state: any) -> ())?, -- RaidSync push for the HUD
}

function Raid.new(config: any, Rules: any, deps: Deps)
	local spec: any = config
	local raid, currency, self = spec.event.raid, spec.event.currency, {}
	local window, live, lastPhase = -1, false, "" -- live: this hour's raid is not won or lost
	local shields: { { taps: number, helpers: { [Player]: boolean } } } = {}
	local joined: { [Player]: boolean }, broken = {}, 0

	function self.state(at: number): { [string]: any }
		local phase, secs = Rules.raid(config, at)
		phase = if Rules.event(config, at, deps.placeId) then phase else "off"
		return { phase = phase, left = secs, shields = #shields - broken, total = #shields }
	end

	local function publish(at: number)
		if deps.publish then
			local state = self.state(at)
			for _, p in deps.players() do
				deps.publish(p, state)
			end
		end
	end

	local function finish(won: boolean)
		live = false
		local list = {}
		for p in joined do
			table.insert(list, p)
			if won then
				deps.pay(p, currency, raid.win)
				deps.pay(p, config.train.currency, deps.income(p) * 60 * raid.winMinutes)
			end
		end
		if deps.ended then
			deps.ended(won, list)
		end
	end

	-- A 1-second server tick: opens a raid when the clock turns "on", ends a lost one when
	-- it runs out, and republishes on every phase flip.
	function self.tick(at: number)
		local phase = self.state(at).phase
		if phase == "on" and at // raid.every ~= window then
			window, live, joined, shields, broken = at // raid.every, true, {}, {}, 0
			for _ = 1, Rules.raidShields(config, #deps.players()) do
				table.insert(shields, { taps = 0, helpers = {} })
			end
			if deps.spawn then
				deps.spawn(#shields)
			end
		elseif phase ~= "on" and live then
			finish(false)
		end
		if phase ~= lastPhase then
			lastPhase = phase
			publish(at)
		end
	end

	-- Raid Revive: counts the player in this live raid again (the win pays them); false when
	-- no raid is live. The server moves them back onto the deck.
	function self.rejoin(player: Player): boolean
		if live then
			joined[player] = true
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
			deps.pay(player, currency, raid.join)
		end
		local hammer = dive and deps.canDive and deps.canDive(player)
		shield.taps = math.min(raid.taps, shield.taps + (if hammer then raid.dive else 1))
		shield.helpers[player] = true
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
			publish(at)
		end
		return true
	end
	return self
end

return Raid
