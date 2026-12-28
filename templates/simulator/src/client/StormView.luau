--!strict
-- Storm Breaker's world dressing (#1830 P3): while the fight runs, the cloud wears its
-- weak spots — pooled glowing markers at StormBreaker.spots(seed, phase, t), each mapped
-- yaw/pitch onto the cloud's bounding sphere and popping a sparkle on every hop. The pool
-- is capped and parks under the world when idle. A tap on the cloud calls the injected
-- hit(onSpot) once; the server judges the damage. P2 wires it; nothing mounts it yet.
local StormView = {}

StormView.SPOTS = 3 -- the most a phase carries (StormBreaker.PHASES[3].spots)
StormView.RINGS = 4 -- at most this many telegraphs live at once
StormView.FLASH = 0.35 -- seconds a landed strike flashes before it parks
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
	local rings = {} -- telegraph discs: a flat cylinder per live strike, sky till it lands
	for i = 1, StormView.RINGS do
		local p = rbx.Instance.new("Part")
		p.Name, p.Shape = `Ring{i}`, rbx.Enum.PartType.Cylinder
		p.Anchored, p.CanCollide, p.CastShadow = true, false, false
		p.Material, p.Color = rbx.Enum.Material.SmoothPlastic, rbx.Color3.fromHex(tokens.skyDeep)
		p.Position, p.Orientation, p.Parent = park, V3.new(0, 0, 90), d.into -- cylinder axis up
		rings[i] = { part = p, at = -1 }
	end
	local api, lastHop = { spots = spots, rings = rings, park = park }, {}

	-- The fight paint for `t` seconds in: spot markers on their hops, rings filling.
	function api.step(t: number, phase: number, on: boolean)
		if not on then
			for _, s in spots do
				s.Position = park
			end
			for _, r in rings do
				r.part.Position, r.at = park, -1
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
		local live = 1 -- strikes due inside warn live; landed ones flash FLASH seconds
		for k = 1, StormView.RINGS * 2 do -- a generous scan; only the pool's share shows
			if live > StormView.RINGS then
				break
			end
			local st = storm.strike(d.seed, phase, k, 0)
			local warnAt = st.at - p.warn
			if warnAt > t then
				break -- strikes only come later; the list is sorted by `at`
			end
			if st.at + StormView.FLASH < t then
				continue -- long landed
			end
			local r = rings[live]
			live += 1
			r.at = st.at
			local grow = math.clamp((t - warnAt) / p.warn, 0, 1) -- fills over warn seconds
			local landed = t >= st.at
			local radius = if landed then st.radius else math.max(1, st.radius * grow)
			r.part.Size = V3.new(0.3, radius * 2, radius * 2)
			r.part.Position = d.plaza + V3.new(st.x, 0.5, st.z)
			r.part.Color = rbx.Color3.fromHex(if landed then tokens.premium else tokens.skyDeep)
		end
		for i = live, StormView.RINGS do
			rings[i].part.Position, rings[i].at = park, -1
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
