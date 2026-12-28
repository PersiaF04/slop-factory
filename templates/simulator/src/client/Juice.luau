--!strict
-- Juice (#1756 C6): the one kit every minigame's feel goes through, so a boss hit in Defence
-- and a landing in Kite Dive kick the same way. Named shakes and FOV punches go through the
-- camera owner (ui/CameraFx); hit-stop and slow-mo bend a game clock, now(), that a minigame's
-- client visuals read instead of os.clock (the server never stops); sounds go through the
-- Audio API Sfx with a pitch that climbs with a combo; number pops through FxPool. Reduced
-- motion and Effects: Lite (Motion's gate) skip the stops, slow-mo, shakes and punches.
--
--   local juice = Juice.new({ motion = env.motion, camera = env.camera, fx = env.fx, sfx = sfx, clock = os.clock })
--   juice.impact("boss")              -- 60 ms hit-stop + the boss shake
--   juice.sound("ringChime", combo)   -- pitch rises a step a combo, capped
--   drones.mount(env, { now = juice.now, ... })
local Juice = {}

Juice.SHAKE = table.freeze({ tap = 0.25, hit = 0.6, land = 0.9, boss = 1.4 }) -- degrees
Juice.PUNCH = table.freeze({ land = 3, boss = 5, boost = 8 }) -- FOV degrees
Juice.STOP = table.freeze({ hit = 0, land = 0, boss = 0.06 }) -- seconds of hit-stop per impact
Juice.MAX_STOP = 0.2 -- seconds: a hit-stop never holds longer, however many stack
Juice.COMBO_STEP = 0.04 -- pitch added per combo step
Juice.COMBO_CAP = 12 -- steps: past this the pitch holds (1.48)

export type Deps = {
	motion: any, -- ui/Motion: enabled() is false under reduced motion or Effects: Lite
	camera: any?, -- ui/CameraFx: shake(degrees), punch(degrees)
	fx: any?, -- ui/FxPool: pop(part, text)
	sfx: any?, -- framework Sfx: play(cue, speed)
	clock: () -> number, -- os.clock
}

-- The playback speed for a cue at `combo` (0 plays at 1).
function Juice.pitch(combo: number?): number
	local n = math.clamp(math.floor(combo or 0), 0, Juice.COMBO_CAP)
	return 1 + n * Juice.COMBO_STEP
end

-- How much of [a, b] lies inside [lo, hi].
local function overlap(a: number, b: number, lo: number, hi: number): number
	return math.max(0, math.min(b, hi) - math.max(a, lo))
end

function Juice.new(deps: Deps)
	local api = {}
	local last = deps.clock()
	local game = 0
	local stop = { from = 0, to = 0 }
	local slow = { from = 0, to = 0, scale = 1 }

	-- The game clock: real seconds, less any hit-stop, slowed through a slow-mo.
	function api.now(): number
		local real = deps.clock()
		local frozen = overlap(last, real, stop.from, stop.to)
		local slowed = math.max(0, overlap(last, real, slow.from, slow.to) - frozen)
		game += (real - last) - frozen - slowed * (1 - slow.scale)
		last = real
		return game
	end

	-- Freeze the game clock for `seconds` (stacked stops extend, up to MAX_STOP).
	function api.hitStop(seconds: number)
		if seconds <= 0 or not deps.motion.enabled() then
			return
		end
		local t = deps.clock()
		api.now() -- bank the time before the stop
		local from = if stop.to > t then stop.from else t
		stop.from, stop.to = from, math.min(from + Juice.MAX_STOP, math.max(stop.to, t + seconds))
	end

	-- Run the game clock at `scale` for `seconds` of real time (a photo finish, a Perfect).
	function api.slowmo(scale: number, seconds: number)
		if not deps.motion.enabled() then
			return
		end
		api.now()
		local t = deps.clock()
		slow.from, slow.to, slow.scale = t, t + seconds, math.clamp(scale, 0.05, 1)
	end

	function api.shake(kind: string)
		local amount = Juice.SHAKE[kind]
		if amount and deps.camera then
			deps.camera.shake(amount) -- CameraFx skips it under Motion's gate
		end
	end

	function api.punch(kind: string)
		local amount = Juice.PUNCH[kind]
		if amount and deps.camera then
			deps.camera.punch(amount)
		end
	end

	-- A named impact: its hit-stop, its shake and, where it has one, its punch.
	function api.impact(kind: string)
		api.hitStop(Juice.STOP[kind] or 0)
		api.shake(kind)
		api.punch(kind)
	end

	function api.sound(cue: string, combo: number?)
		if deps.sfx then
			deps.sfx.play(cue, Juice.pitch(combo))
		end
	end

	function api.pop(part: any, text: string)
		if deps.fx then
			deps.fx.pop(part, text)
		end
	end

	return api
end

return table.freeze(Juice)
