--!strict
-- WindTap (#1137, change 6 of #1131): the pure half of "every tap feels like wind". Taps that
-- land close together aggregate into ONE rising number, and the kite string's tug grows with the
-- streak. client/ui/TapWind draws it; the number is always a server-confirmed gain, never the tap.
--
--   local pop = WindTap.new()
--   local fresh = WindTap.add(pop, gain, os.clock())   -- true: start a new number
--   label.Text = WindTap.text(pop, "Breeze", Feedback.short)
--   local x, y = WindTap.place(tapX, tapY, rect)        -- the tap point, kept on the button

local WindTap = {}

WindTap.WINDOW = 0.6 -- s: gains (or taps) this close together build one number (or streak)
WindTap.LIFT = 40 -- px the number starts above the tap, clear of the thumb
-- The number sits still as a streak builds (Persia, 12-26: tone the breeze pop down); the knobs
-- stay so a game can turn the climb and growth back on.
WindTap.RISE = 0 -- px the number climbs per merged gain,
WindTap.RISE_MAX = 0 -- up to this
WindTap.GROW = 0 -- the number's size grows per merged gain,
WindTap.GROW_MAX = 1 -- up to this
-- How hard a tap tugs the kite string (KiteWorld's tug, 0..1): base, plus step a streak tap,
-- up to max.
WindTap.TUG = table.freeze({ base = 0.45, step = 0.04, max = 0.85 })
-- Rapid-tap juice (#888): the streak climbs the swoosh's pitch and wobbles the camera. A lone
-- tap plays flat and steady; a streak pitches up and shakes, both capped.
WindTap.JUICE = table.freeze({
	pitchBase = 1, -- PlaybackSpeed of a lone tap's whoosh
	pitchStep = 0.05, -- up a semitone-ish per streak tap
	pitchMax = 1.6,
	shakeStep = 0.06, -- degrees of wobble per streak tap (none on the first)
	shakeMax = 0.5,
})
-- The swoosh at the tap point: a one-shot 2x2 flipbook a few studs in front of the camera.
WindTap.SWOOSH = table.freeze({
	texture = "rbxasset://textures/particles/smoke_main.dds", -- engine-bundled
	count = 1, -- FxPool caps a burst at 8
	lifetime = 0.24, -- the sheet's frames play once over this
	depth = 6, -- studs from the camera
})
-- "+12 Breeze": the short amount, then the spec's currency name.
WindTap.TEXT = table.freeze({ pop = "%s %s" })

export type Run = { total: number, count: number, last: number }

function WindTap.new(): Run
	return { total = 0, count = 0, last = -math.huge }
end

-- Is the run still building at `now`?
function WindTap.live(run: Run, now: number): boolean
	return now - run.last <= WindTap.WINDOW
end

-- Add `amount` at `now`; true when the window had closed, so this starts a fresh run.
function WindTap.add(run: Run, amount: number, now: number): boolean
	local fresh = not WindTap.live(run, now)
	if fresh then
		run.total, run.count = 0, 0
	end
	run.total += amount
	run.count += 1
	run.last = now
	return fresh
end

-- Pixels the number has risen above its start, and its size factor.
function WindTap.rise(run: Run): number
	return math.min((run.count - 1) * WindTap.RISE, WindTap.RISE_MAX)
end

function WindTap.grow(run: Run): number
	return math.min(1 + (run.count - 1) * WindTap.GROW, WindTap.GROW_MAX)
end

function WindTap.text(run: Run, currency: string, short: (number) -> string): string
	return string.format(WindTap.TEXT.pop, short(run.total), currency)
end

export type Rect = { x: number, y: number, w: number, h: number }

-- The point to draw at: the tap clamped onto `rect` (the button), or its centre without one.
function WindTap.place(x: number?, y: number?, rect: Rect): (number, number)
	if x and y then
		return math.clamp(x, rect.x, rect.x + rect.w), math.clamp(y, rect.y, rect.y + rect.h)
	end
	return rect.x + rect.w / 2, rect.y + rect.h / 2
end

-- How hard (0..1) the `count`th tap of a streak tugs the string.
function WindTap.tug(count: number): number
	return math.min(WindTap.TUG.base + (count - 1) * WindTap.TUG.step, WindTap.TUG.max)
end

-- The `count`th streak tap's whoosh speed, and how many degrees it wobbles the camera.
function WindTap.pitch(count: number): number
	local j = WindTap.JUICE
	return math.min(j.pitchBase + (count - 1) * j.pitchStep, j.pitchMax)
end

function WindTap.shake(count: number): number
	local j = WindTap.JUICE
	return math.min((count - 1) * j.shakeStep, j.shakeMax)
end

return table.freeze(WindTap)
