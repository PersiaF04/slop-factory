-- Sky Rings on the server (#852 lane D): each player's run through the open trail. A client
-- says only which ring it flew through; the server checks the trail, the order and that the ring
-- is within kite reach of the player's character, then pays the shower once per trail: when the
-- last ring is passed, or on the tick after the trail closes. SkyRings and the deps are
-- injected so specs run under Lune.
local Rings = {}

export type Deps = {
	anchor: () -> { x: number, y: number, z: number }?, -- the train pad, once the map is up
	at: (player: Player) -> { x: number, y: number, z: number }?, -- the character's root
	gain: (player: Player) -> number, -- one Train at the player's current gain
	pay: (player: Player, breeze: number, rare: boolean) -> { any }?,
	roll: () -> number,
	tutorial: any?, -- shared/Tutorials' server API, wired after init.server builds it
	record: ((player: Player, score: number) -> any?)?, -- MinigameStats.record for the card
	send: ((player: Player, result: any) -> ())?, -- MinigameResult to that client
}

function Rings.new(spec: any, seed: number, SkyRings: any, deps: Deps)
	local self, runs = {}, {} :: { [Player]: any }

	local function settle(player: Player)
		local run = runs[player]
		local guided = deps.tutorial and deps.tutorial.active(player, "rings")
		local breeze, rare = SkyRings.settle(spec, run, deps.gain(player), deps.roll())
		local rewards = if breeze > 0 then deps.pay(player, breeze, rare) else nil
		if guided and run.passed >= spec.count then
			deps.tutorial.finish(player, "rings")
		end
		-- Every run ends on the shared result card (#1756 bug 5), not only the guided one.
		local result = run.passed > 0 and deps.record and deps.record(player, run.passed)
		if result and deps.send then
			result.rewards = rewards or {}
			deps.send(player, result)
		end
	end

	-- A PassRing intent at the server's `now`. Returns ok and why not.
	function self.pass(player: Player, now: number, i: number): (boolean, string?)
		local root, n, anchor = deps.at(player), SkyRings.trail(spec, now), deps.anchor()
		if not root or not anchor then
			return false, if root then "no sky yet" else "no character"
		elseif not n then
			return false, "no trail is open"
		end
		local guided = deps.tutorial and not deps.tutorial.done(player, "rings")
		local spot = SkyRings.spot(spec, anchor, n, i, seed)
		local dx, dy, dz = root.x - spot.x, root.y - spot.y, root.z - spot.z
		local away = math.max(math.sqrt(dx * dx + dy * dy + dz * dz) - SkyRings.SKY.reach, 0)
		away /= if guided then SkyRings.PRACTICE_SCALE else 1
		runs[player] = runs[player] or { trail = -1, passed = 0 }
		local ok, why = SkyRings.pass(spec, runs[player], now, i, away)
		if ok and guided and not deps.tutorial.active(player, "rings") then -- a first pass without a Go still enters the run
			guided = deps.tutorial.enter(player, "rings")
		end
		if ok and guided then
			deps.tutorial.advance(player, "rings", "ring")
		end
		if ok and i == spec.count then
			settle(player)
		end
		return ok, why
	end

	-- A 1-second tick: a run whose trail has closed pays what it passed.
	function self.tick(now: number)
		for player, run in runs do
			if SkyRings.trail(spec, now) ~= run.trail then
				settle(player)
				runs[player] = nil
			end
		end
	end

	function self.leave(player: Player)
		runs[player] = nil
	end

	function self.wire(api: any, record: any, send: any)
		deps.tutorial, deps.record, deps.send = api, record, send
	end

	return self
end

return Rings
