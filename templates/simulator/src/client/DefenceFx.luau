--!strict
-- Critter Defence's combat feel (#1611 redesign): the client's read of what the server's
-- march did this tick. From one DefenceSync state to the next it derives events — a drone's
-- hp drop is a hit (pooled Highlight flash + a species Beam from the nearest tower in
-- range), a gone id is a kill (coin pop) or a leak (Anchor thud), a first-seen boss is the
-- walker's intro (horn + wobble), and a lives drop is Anchor damage. Impact sounds run the
-- Audio API: AudioPlayer -> AudioLimiter -> AudioEmitter at the spot. Camera shake fires
-- only on boss hits and Anchor damage; its reduced-motion gate is CameraFx's own.
--
--   local fx = DefenceFx.mount(env, { rbx, parent, layout, camera, sfx, adornee })
--   fx.render(state) -- after drones.render, same push

local DefenceFx = {}

DefenceFx.POPS = 8 -- parked coin-pop emitters, burst through env.fx
DefenceFx.SHOTS = 10 -- pooled volley Beams
DefenceFx.EMITTERS = 4 -- pooled positional impact emitters
DefenceFx.PARK = { 0, -400, 0 }

-- A tower species' volley look: Beam colour and width per the critter's style.
DefenceFx.VOLLEY = table.freeze({
	gale_moth = { color = "#8fd3ff", width = 0.8 }, -- a gust stream
	thunder_ray = { color = "#ffe45e", width = 0.5 }, -- a chain zap
	puff_sprite = { color = "#c35fff", width = 1.4 }, -- a spore burst
	leaf_glider = { color = "#7fc46b", width = 0.35 }, -- a long dart
})
DefenceFx.CUES = table.freeze({ -- sfx_<cue> asset ids from the game's uploaded sounds
	hit = "honkBoing",
	kill = "kazooFanfare",
	boss = "bassBoom",
	anchor = "recordScratch",
})
DefenceFx.BOSS_SECONDS = 2 -- the walker's warning beat before its horn lands
DefenceFx.FLASH_SECONDS = 0.12 -- hit-flash Highlight pulse duration

function DefenceFx.flashActive(hitAt: number?, now: number): boolean
	return hitAt ~= nil and now >= hitAt and now - hitAt < DefenceFx.FLASH_SECONDS
end

function DefenceFx.burstCount(boss: boolean?, lite: boolean): number
	return if lite then 0 elseif boss then 8 else 4
end

export type Event = { kind: string, id: number?, route: string?, d: number, boss: boolean? }

-- The pure diff: what happened between two sync states. `lives` falling marks a leak vs a
-- kill; a first-seen boss id is the intro; an enemy hp drop is a hit.
function DefenceFx.events(last: any?, state: any): { Event }
	local out = {}
	local before, now = {}, {}
	for _, e in (last and last.enemies) or {} do
		before[e.id] = e
	end
	for _, e in state.enemies or {} do
		now[e.id] = true
		local was = before[e.id]
		if was == nil then
			if e.boss then
				table.insert(out, { kind = "boss", id = e.id, route = e.route, d = e.d })
			end
		elseif e.hp < was.hp then
			table.insert(out, { kind = "hit", id = e.id, route = e.route, d = e.d, boss = e.boss })
		end
	end
	for _, e in before do
		if not now[e.id] then
			table.insert(out, {
				kind = if last and (state.lives or 0) < (last.lives or 0) then "leak" else "kill",
				id = e.id,
				route = e.route,
				d = e.d,
				boss = e.boss,
			})
		end
	end
	if last and (state.lives or 0) < (last.lives or 0) then
		table.insert(out, { kind = "anchor", d = math.huge }) -- d pins it past the Anchor end
	end
	return out
end

-- The tower nearest a strike at route distance `d` and inside its species' range — the
-- volley Beam's other end. `towers.spec` is Defence.TOWERS; `tw.route` nil means any route.
function DefenceFx.shooter(towers: any, route: string?, d: number): (any?, number)
	local best, bestDist = nil, math.huge
	local ex, ez
	if towers.at then
		ex, ez = towers.at(route or "main", d)
	end
	for _, tw in towers.list or {} do
		local spec = towers.spec[tw.towerId]
		local off = if tw.dist ~= nil
			then math.abs(tw.dist - d)
			elseif ex and tw.x and tw.z then math.sqrt((tw.x - ex) ^ 2 + (tw.z - ez) ^ 2)
			else math.huge
		if
			(tw.route == nil or tw.route == route)
			and spec
			and off <= spec.range
			and off < bestDist
		then
			best, bestDist = tw, off
		end
	end
	return best, bestDist
end

export type Deps = {
	rbx: any, -- Instance/Vector3/CFrame/Color3/UDim2/ColorSequence/NumberRange
	parent: any, -- where the pools live (workspace or a folder)
	fx: any, -- env.fx (client/ui/FxPool): hit Highlights and coin bursts stay in its budget
	layout: any, -- shared/DefenceLayout
	towerSpec: any, -- Defence.TOWERS: species range for the volley ends
	isBoss: ((wave: number) -> boolean)?, -- Defence.isBoss: the warning beat
	camera: any?, -- env.camera: shake, gated by reduced motion inside CameraFx
	sfx: ((cue: string) -> string?)?, -- uploaded asset id per cue; silent when nil
	adornee: ((id: number) -> any?)?, -- a drone's body part for the hit flash
	towerAdornee: ((uid: string) -> any?)?, -- a tower stand part for the tower hit flash
	now: (() -> number)?,
	delay: ((seconds: number, fn: () -> ()) -> ())?, -- task.delay in prod
	origin: (() -> any?)?, -- the arena's pivot CFrame now: DefenceLayout is plateau-local
}

function DefenceFx.mount(env: any, deps: Deps)
	local rbx, layout = deps.rbx, deps.layout
	local v = rbx.Vector3.new
	local now = deps.now or os.clock
	local delay: (number, () -> ()) -> () = deps.delay
		or function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end
	local motion = env and env.motion
	local last = nil

	-- Positional audio: EMITTERS holder parts parked under the plateau; a fired cue runs
	-- AudioPlayer -> Wire -> AudioEmitter at the spot (AudioLimiter upstream caps bursts).
	local emitters = {}
	local limiter = rbx.Instance.new("AudioLimiter")
	limiter.Parent = deps.parent
	for _ = 1, DefenceFx.EMITTERS do
		local holder = rbx.Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.Transparency = true, false, 1
		holder.Position, holder.Parent = v(table.unpack(DefenceFx.PARK)), deps.parent
		local emit = rbx.Instance.new("AudioEmitter")
		emit.Parent = holder
		local wire = rbx.Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = limiter, emit
		wire.Parent = emit
		table.insert(emitters, { holder = holder, emit = emit, busyUntil = 0 })
	end

	-- A DefenceLayout point (plateau-local) `y` studs up, carried onto the arena where it was
	-- built; without an origin (specs, or while the arena streams in) it stays local.
	local function world(x: number, y: number, z: number): any
		local o = deps.origin and deps.origin()
		return if o then o:PointToWorldSpace(v(x, y, z)) else v(x, y, z)
	end

	local function sound(cue: string, at: any)
		local id = deps.sfx and deps.sfx(cue)
		if not id then
			return
		end
		for _, slot in emitters do
			if now() >= slot.busyUntil then
				slot.busyUntil = now() + 1
				slot.holder.Position = at
				local player = rbx.Instance.new("AudioPlayer")
				player.Asset = id
				local wire = rbx.Instance.new("Wire")
				wire.SourceInstance, wire.TargetInstance = player, limiter
				player.Parent, wire.Parent = slot.holder, player
				player:Play()
				return
			end
		end
	end

	-- Coin pops: an emitter on a parked holder, burst at the kill point through fx.particles.
	local pops, nextPop = {}, 1
	for _ = 1, DefenceFx.POPS do
		local holder = rbx.Instance.new("Part")
		holder.Anchored, holder.CanCollide, holder.Transparency = true, false, 1
		holder.Position, holder.Parent = v(table.unpack(DefenceFx.PARK)), deps.parent
		local emitter = rbx.Instance.new("ParticleEmitter")
		emitter.Rate, emitter.Lifetime = 0, rbx.NumberRange.new(0.4)
		emitter.Speed = rbx.NumberRange.new(8) -- NumberRange, like Lifetime: a bare number throws
		emitter.Parent = holder
		table.insert(pops, { holder = holder, emitter = emitter })
	end

	-- Pooled volley Beams: two attachments per beam, end points placed per shot.
	local shots = {}
	for _ = 1, DefenceFx.SHOTS do
		local a, b = rbx.Instance.new("Attachment"), rbx.Instance.new("Attachment")
		a.Parent, b.Parent = deps.parent, deps.parent
		local beam = rbx.Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.Enabled = a, b, false
		beam.Parent = deps.parent
		table.insert(shots, { a = a, b = b, beam = beam })
	end

	local function point(route: string?, d: number)
		local x, z = layout.at(route or "main", math.min(d, layout.length(route or "main")))
		return world(x, 3, z)
	end

	local function volley(ev: any, state: any)
		-- The volley Beam is juice (#1569): under Effects: Lite the hit's sound and the
		-- drone's flash still play; FxPool's Lite read parks the beam.
		if deps.fx.lite and deps.fx.lite() then
			return
		end
		local tw = DefenceFx.shooter(
			{ list = state.towers, spec = deps.towerSpec, at = layout.at },
			ev.route,
			ev.d
		)
		local style = tw and DefenceFx.VOLLEY[tw.towerId]
		if not style then
			return
		end
		local stand = deps.towerAdornee and tw.uid and deps.towerAdornee(tw.uid)
		local th = stand and deps.fx.lease("highlight")
		if th then
			th.FillColor, th.FillTransparency, th.Adornee =
				rbx.Color3.fromHex(style.color), 0.35, stand
			th.Parent = deps.parent
			delay(DefenceFx.FLASH_SECONDS, function()
				deps.fx.release(th)
			end)
		end
		for _, shot in shots do
			if not shot.beam.Enabled then
				shot.beam.Enabled = true
				shot.beam.Color = rbx.ColorSequence.new(rbx.Color3.fromHex(style.color))
				shot.beam.Width0, shot.beam.Width1 = style.width, style.width
				local from = if tw.dist ~= nil
					then point(tw.route, tw.dist)
					else world(tw.x or 0, 3, tw.z or 0)
				local to = point(ev.route, ev.d)
				shot.a.WorldPosition, shot.b.WorldPosition = from, to
				delay(0.15, function()
					shot.beam.Enabled = false
				end)
				return
			end
		end
	end

	local api = {}
	local warnedFor = -1 -- the wave the boss warning already sounded for

	-- One DefenceSync push: derive what changed, fire the pools for each event.
	function api.render(state: any)
		-- The walker's warning beat (#1611): a boss wave's last BOSS_SECONDS of build gets a
		-- horn and a burst at the Seam mouth, once per wave.
		if
			state.phase == "build"
			and deps.isBoss
			and deps.isBoss((state.wave or 0) + 1)
			and (state.left or math.huge) <= DefenceFx.BOSS_SECONDS
			and warnedFor ~= (state.wave or 0) + 1
		then
			warnedFor = (state.wave or 0) + 1
			local at = point("main", 0)
			local pop = pops[nextPop]
			nextPop = nextPop % #pops + 1
			pop.holder.Position = at
			deps.fx.particles(pop.emitter, 6)
			sound(DefenceFx.CUES.boss, at)
		end
		for _, ev in DefenceFx.events(last, state) do
			local at = point(ev.route, ev.d)
			if ev.kind == "hit" then
				-- A hit flash: a white Highlight leased from FxPool for a blink; nil when its
				-- budget is spent or Lite is on, and the hit just goes unflashed.
				local body = deps.adornee and ev.id and deps.adornee(ev.id)
				local h = body and deps.fx.lease("highlight")
				if h then
					h.FillColor, h.Adornee = rbx.Color3.fromHex("#ffffff"), body
					h.Parent = deps.parent
					delay(DefenceFx.FLASH_SECONDS, function()
						deps.fx.release(h)
					end)
				end
				volley(ev, state)
				sound(DefenceFx.CUES.hit, at)
				if ev.boss and deps.camera then
					deps.camera.shake(0.6) -- only boss hits and the Anchor wobble the view
				end
			elseif ev.kind == "kill" then
				local lite = motion ~= nil and motion.lite ~= nil and motion.lite() == true
				local n = DefenceFx.burstCount(ev.boss, lite)
				if n > 0 then
					local pop = pops[nextPop]
					nextPop = nextPop % #pops + 1
					pop.holder.Position = at
					deps.fx.particles(pop.emitter, n)
				end
				sound(DefenceFx.CUES.kill, at)
			elseif ev.kind == "boss" then
				sound(DefenceFx.CUES.boss, at)
				if deps.camera then
					deps.camera.shake(0.8)
				end
			elseif ev.kind == "anchor" then
				sound(DefenceFx.CUES.anchor, at)
				if deps.camera then
					deps.camera.shake(1)
				end
			end
		end
		last = state
	end

	return api
end

return table.freeze(DefenceFx)
