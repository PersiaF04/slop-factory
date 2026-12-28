--!strict
-- Storm Breaker's world dressing (#1830 P3): while the fight runs, the cloud wears its
-- weak spots — pooled glowing markers at StormBreaker.spots(seed, phase, t), each mapped
-- yaw/pitch onto the cloud's bounding sphere and popping a sparkle on every hop. The pool
-- is capped and parks under the world when idle. A tap on the cloud calls the injected
-- hit(onSpot) once; the server judges the damage. P2 wires it; nothing mounts it yet.
local StormView = {}

StormView.SPOTS = 3 -- the most a phase carries (StormBreaker.PHASES[3].spots)
StormView.REACH = 5 -- studs: a tap this near a live spot counts as on it
StormView.PARK = { 0, -400, 0 } -- where idle pool members wait (Vector3 once rbx is in)
StormView.TEXT = table.freeze({ hop = "✦" }) -- the sparkle a hopping spot pops

export type Deps = {
	rbx: any,
	tokens: any,
	storm: any, -- shared/StormBreaker
	cloud: any,
	plaza: any,
	into: any,
	seed: number, -- cloud part, plaza centre, world folder
	hit: (onSpot: boolean) -> (),
	tap: ((cloud: any, fn: (pos: any) -> ()) -> ())?, -- binds cloud taps
	juice: any?, -- pops the hop sparkle; nil-safe
}

function StormView.mount(d: Deps)
	local rbx, tokens, storm = d.rbx, d.tokens, d.storm
	local V3 = rbx.Vector3
	local park = V3.new(unpack(StormView.PARK))
	local spots = {}
	for i = 1, StormView.SPOTS do -- a weak-spot marker: a premium-gold neon ball
		local p = rbx.Instance.new("Part")
		p.Name, p.Shape = `Spot{i}`, rbx.Enum.PartType.Ball
		p.Anchored, p.CanCollide, p.CastShadow = true, false, false
		p.Material, p.Color = rbx.Enum.Material.Neon, rbx.Color3.fromHex(tokens.premium)
		p.Size, p.Position, p.Parent = V3.one * 2.4, park, d.into
		spots[i] = p
	end
	local function sphereAt(yaw: number, pitch: number): any -- on the cloud's surface
		local c, r = d.cloud.Position, d.cloud.Size.Magnitude / 2 * 0.55
		return c
			+ V3.new(
					math.cos(yaw) * math.cos(pitch),
					math.sin(pitch),
					math.sin(yaw) * math.cos(pitch)
				)
				* r
	end
	local api, lastHop = { spots = spots, park = park }, {}

	-- The fight paint for `t` seconds in: spot markers on their hops.
	function api.step(t: number, phase: number, on: boolean)
		if not on then
			for _, s in spots do
				s.Position = park
			end
			return
		end
		local p = storm.PHASES[phase]
		local hop = math.floor(t / p.hop)
		for i, s in storm.spots(d.seed, phase, t) do
			local marker = spots[i]
			marker.Position = sphereAt(s.yaw, s.pitch)
			if d.juice and lastHop[i] and lastHop[i] ~= hop then -- each hop pops a sparkle
				d.juice.pop(marker, StormView.TEXT.hop)
			end
			lastHop[i] = hop
		end
		for i = p.spots + 1, StormView.SPOTS do -- a thinner phase parks the rest
			spots[i].Position = park
			lastHop[i] = nil
		end
	end

	if d.tap then -- the whole cloud is a tap target; near a live spot is on it
		d.tap(d.cloud, function(pos: any)
			local onSpot = false
			for _, s in spots do
				if s.Position ~= park and (pos - s.Position).Magnitude <= StormView.REACH then
					onSpot = true
					break
				end
			end
			d.hit(onSpot)
		end)
	end
	return api
end

return StormView
