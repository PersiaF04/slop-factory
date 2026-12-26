-- Sky Rings on the server (#852 lane D): each player's run through the open trail. A client
-- says only which ring it flew through; the server checks the trail, the order and that the ring
-- is within kite reach of the player's character, then pays the shower once per trail: when the
-- last ring is passed, or on the tick after the trail closes. SkyRings and the deps are
-- injected so specs run under Lune.
local Rings = {}

Rings.SKY = {
	lift = 40, -- studs above the anchor the trail flies at
	span = { x = 60, y = 12, z = 30 }, -- half-size of the box the rings wander in
	reach = 30, -- how far a kite flies from its player (PlayerKites: up to about 28)
}

export type Deps = {
	anchor: () -> { x: number, y: number, z: number }?, -- the train pad, once the map is up
	at: (player: Player) -> { x: number, y: number, z: number }?, -- the character's root
	gain: (player: Player) -> number, -- one Train at the player's current gain
	pay: (player: Player, breeze: number, rare: boolean) -> (),
	roll: () -> number,
}

-- Ring `i` of trail `n` in world studs.
function Rings.spot(SkyRings: any, spec: any, anchor: any, n: number, i: number, seed: number): any
	local r, s, a = SkyRings.ring(spec, n, i, seed), Rings.SKY.span, anchor
	return { x = a.x + r.x * s.x, y = a.y + Rings.SKY.lift + r.y * s.y, z = a.z + r.z * s.z }
end

function Rings.new(spec: any, seed: number, SkyRings: any, deps: Deps)
	local self, runs = {}, {} :: { [Player]: any }

	local function settle(player: Player)
		local breeze, rare = SkyRings.settle(spec, runs[player], deps.gain(player), deps.roll())
		if breeze > 0 then
			deps.pay(player, breeze, rare)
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
		local spot = Rings.spot(SkyRings, spec, anchor, n, i, seed)
		local dx, dy, dz = root.x - spot.x, root.y - spot.y, root.z - spot.z
		local away = math.max(math.sqrt(dx * dx + dy * dy + dz * dz) - Rings.SKY.reach, 0)
		runs[player] = runs[player] or { trail = -1, passed = 0 }
		local ok, why = SkyRings.pass(spec, runs[player], now, i, away)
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
	return self
end

return Rings
