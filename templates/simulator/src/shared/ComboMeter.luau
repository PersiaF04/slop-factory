--!strict
-- ComboMeter (#1203, part of #1175): the Momentum combo counter's pure rules. Its face heats
-- from sky to gold as the server's combo (Rules.COMBO, the "Combo" attribute) climbs, each step
-- punches harder, milestones shake it, a timer ring drains until the combo would break, and a
-- break drops it. Display only: the server decides every combo level and bonus; the client
-- only guesses when the next tap would be too late. Text is a string table (localisable).

local Theme = require("./Theme")

local ComboMeter = {}

ComboMeter.TEXT = table.freeze({ label = "Combo", times = "x%d" })
ComboMeter.MILESTONE = 5 -- every 5th level shakes the meter
-- The face's heat, cool to hot: Theme.base tokens the fill blends across.
ComboMeter.HEAT = table.freeze({ "sky", "accent", "close", "premium" })
-- The MotionScale a step pops from: `low` at combo 2, `high` at the cap.
ComboMeter.PUNCH = table.freeze({ low = 1.12, high = 1.32 })
-- A milestone's shake: a kick in degrees, settled by an underdamped Motion spring.
ComboMeter.SHAKE = table.freeze({ kick = 9, damping = 0.22, hz = 6 })
ComboMeter.SLACK = 0.25 -- at most this much round-trip ping comes off the timer ring

export type Step = "none" | "rise" | "milestone" | "cap" | "hold" | "break"

-- How far the combo has climbed: 1 is 0, `max` is 1.
function ComboMeter.fill(combo: number?, max: number): number
	if max <= 1 then
		return 0
	end
	return math.clamp(((combo or 1) - 1) / (max - 1), 0, 1)
end

-- The meter shows from combo 2: combo 1 is no streak at all.
function ComboMeter.shown(combo: number?): boolean
	return (combo or 1) > 1
end

-- The face colour ("#rrggbb") for `combo`, blended across HEAT in `tokens` (an event theme too).
function ComboMeter.heat(tokens: Theme.Tokens, combo: number?, max: number): string
	local stops = ComboMeter.HEAT
	local at = ComboMeter.fill(combo, max) * (#stops - 1)
	local i = math.min(math.floor(at), #stops - 2)
	local t = tokens :: any
	return Theme.mix(t[stops[i + 1]], t[stops[i + 2]], at - i)
end

-- The scale a step to `combo` punches from: harder as the combo climbs.
function ComboMeter.punch(combo: number?, max: number): number
	local p = ComboMeter.PUNCH
	return p.low + (p.high - p.low) * ComboMeter.fill(combo, max)
end

-- What the change from `from` to `to` plays: a rise, a milestone shake, the cap, a hold (a tap
-- at the cap refreshes the timer), a break (a live streak fell), or none.
function ComboMeter.step(from: number?, to: number?, max: number): Step
	local a, b = from or 1, to or 1
	if b > a then
		if b >= max then
			return "cap"
		end
		return if b % ComboMeter.MILESTONE == 0 then "milestone" else "rise"
	elseif b < a then
		return if a > 1 then "break" else "none"
	end
	return if b > 1 then "hold" else "none"
end

-- Seconds the timer ring runs: the server's window, less the round trip (capped at SLACK) a
-- tap needs to reach the server, so an empty ring never promises a tap that lands too late.
function ComboMeter.window(window: number, ping: number?): number
	return math.max(window - math.clamp(ping or 0, 0, ComboMeter.SLACK), 0)
end

-- The two half-ring gradient rotations (degrees) for `left` of the ring still showing, drawn
-- clockwise from the top: the right half covers 0..180, then the left half 180..360.
function ComboMeter.ring(left: number): (number, number)
	local f = math.clamp(left, 0, 1)
	return math.min(f, 0.5) * 360, 180 + math.max(f - 0.5, 0) * 360
end

function ComboMeter.text(combo: number?): string
	return string.format(ComboMeter.TEXT.times, math.max(math.floor(combo or 1), 1))
end

return table.freeze(ComboMeter)
