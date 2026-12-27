-- The Mega-Wurm (#1017): on the shared `Rules.wurm` clock it rumbles, erupts, and is DEFEATED
-- when gliders pass its head rings enough times, or BURROWED when the eruption runs out. Built
-- like Raid.luau: the server owns the clock, every ring hit and every payout; co-op only, with
-- no damage board. Deps are injected so specs run under Lune.
local Wurm = {}

export type Deps = {
	players: () -> { any },
	pay: (player: any, spice: number, minutes: number) -> (), -- Spice plus own-income minutes
	placeId: number?,
	progress: ((player: any, kind: string, amount: number) -> ())?, -- the wurmHits quest step
	spawn: ((hp: number) -> ())?, -- the Wurm surfaces
	ended: ((outcome: string) -> ())?, -- "defeated" or "burrowed"
	publish: ((player: any, state: any) -> ())?, -- WurmSync push for the HUD
}

function Wurm.new(config: any, Rules: any, deps: Deps)
	local event, self = config.event, {}
	local window, live, outcome, lastPhase = -1, false, nil :: string?, ""
	local hp, max = 0, 0
	local hits: { [any]: number }, rings: { [any]: { [number]: number } } = {}, {}

	-- idle / rumble / erupt from the clock, idle outside the event.
	local function clock(at: number): (string, number)
		local phase, left = Rules.wurm(event, at)
		return if Rules.event(config, at, deps.placeId) then phase else "idle", left
	end
	-- The HUD's view: once this eruption is beaten, "defeated" for the rest of its window.
	function self.state(at: number): { [string]: any }
		local phase, left = clock(at)
		if phase == "erupt" and not live and outcome and at // event.wurm.every == window then
			phase = outcome
		end
		return { phase = phase, left = left, hp = hp, max = max, outcome = outcome }
	end

	local function publish(at: number)
		if deps.publish then
			local state = self.state(at)
			for _, p in deps.players() do
				deps.publish(p, state)
			end
		end
	end

	-- Everyone still here survived it: hitters, and the rest who stayed, are paid by the rules.
	-- Settled when the eruption's window ends, beaten or not: whoever is in the server then
	-- survived it and is paid, so leaving right after the win forfeits nothing but the pay.
	local unsettled = false
	local function finish(won: boolean)
		live, unsettled, outcome = false, false, if won then "defeated" else "burrowed"
		for _, p in deps.players() do
			local spice, minutes = Rules.wurmReward(event, hits[p] or 0, won)
			if spice > 0 or minutes > 0 then
				deps.pay(p, spice, minutes)
			end
			if (hits[p] or 0) > 0 and deps.progress then
				deps.progress(p, "wurmHits", hits[p])
			end
		end
		if deps.ended and not won then
			deps.ended(outcome :: string)
		end
	end

	-- A 1-second server tick: the Wurm surfaces when the clock turns "erupt", burrows when the
	-- eruption runs out unbeaten, and every phase change republishes.
	function self.tick(at: number)
		local phase = clock(at)
		local wurm = event.wurm
		if phase == "erupt" and at // wurm.every ~= window then
			window, live, outcome, hits, rings = at // wurm.every, true, nil, {}, {}
			unsettled = false
			hp = Rules.wurmHp(event, #deps.players())
			max = hp
			if deps.spawn then
				deps.spawn(hp)
			end
		elseif phase ~= "erupt" and (live or unsettled) then
			finish(unsettled) -- a win waits for the window's end; a live Wurm burrows
		end
		phase = self.state(at).phase
		if phase ~= lastPhase then
			lastPhase = phase
			publish(at)
		end
	end

	-- A glider's pass through head ring `ring`, `distance` studs from its centre. False when the
	-- Wurm isn't out, or the pass doesn't count (not gliding, too far, that ring's cooldown).
	function self.hit(player: any, ring: number, gliding: boolean, distance: number, at: number)
		self.tick(at)
		rings[player] = rings[player] or {}
		if not live or not Rules.wurmRingHit(event, gliding, distance, rings[player][ring], at) then
			return false
		end
		rings[player][ring] = at
		hits[player] = (hits[player] or 0) + 1
		hp -= 1
		if hp <= 0 then -- beaten now; the pay waits for the eruption's end (see finish)
			live, unsettled, outcome = false, true, "defeated"
			if deps.ended then
				deps.ended("defeated")
			end
		end
		publish(at)
		return true
	end

	function self.live(): boolean
		return live
	end
	return self
end

return Wurm
