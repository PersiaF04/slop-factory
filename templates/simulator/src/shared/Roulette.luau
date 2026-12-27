--!strict
-- The prize wheel's feel (#1182, part of the #1175 UI upgrade), pure so Lune specs pin it:
-- where the needle lands for the prize the SERVER picked, how it eases out and rebounds off
-- the last peg, when a peg clicks, which rim bulbs are lit, and the free-spin timer's fill.
-- Angles are degrees clockwise from the top; wedge i spans [(i - 1) * slice, i * slice).
-- The wheel only shows the server's pick: nothing here decides or changes a prize.
local Roulette = {}

Roulette.TURNS = 5 -- full turns before the needle starts its run-in
Roulette.TIME = 4.2 -- seconds from tap to rest (a spin, not a UI tween)
Roulette.SETTLE = 0.14 -- the last share of TIME: the needle drifts back off the peg it rode up
Roulette.SPREAD = 0.3 -- the rest point sits up to this share of a wedge off its centre
Roulette.OVERSHOOT = 0.35 -- the ride past the rest point, as a share of half a wedge
Roulette.FLICK = 7 -- degrees a peg knocks the needle back, decaying over FLICK_TIME
Roulette.FLICK_TIME = 0.09
Roulette.MIN_TICK = 0.045 -- seconds between peg clicks, so the fast start is a rattle, not noise
Roulette.BULBS = 16
-- Seconds per chase step: a lazy idle chase, a fast run while spinning, a flash on the win.
Roulette.BEAT = table.freeze({ idle = 0.3, spin = 0.06, win = 0.14 })

function Roulette.slice(n: number): number
	return 360 / n
end

-- The wedge (1..n) a needle angle points at.
function Roulette.wedge(angle: number, n: number): number
	return math.floor((angle % 360) / Roulette.slice(n)) + 1
end

-- The rest angle for wedge `index`: TURNS full turns past `from`, then on to the wedge, offset
-- by `jitter` (-1..1, cosmetic) so landings don't all hit dead centre.
function Roulette.target(from: number, index: number, n: number, jitter: number): number
	local s = Roulette.slice(n)
	local spot = (index - 0.5) * s + math.clamp(jitter, -1, 1) * Roulette.SPREAD * s
	return from + Roulette.TURNS * 360 + ((spot - from) % 360)
end

-- Degrees the needle rides past its rest point; it stays inside the winning wedge.
function Roulette.over(n: number): number
	return Roulette.OVERSHOOT * Roulette.slice(n) / 2
end

-- The needle at t (0..1 of TIME): a quartic ease-out to `to + over`, so pegs click slower and
-- slower, then a smooth drift back to `to` as if the last peg pushed it home.
function Roulette.angle(from: number, to: number, t: number, over: number): number
	if t >= 1 then
		return to
	end
	local run = 1 - Roulette.SETTLE
	if t <= run then
		local u = math.max(0, t) / run
		return from + (to + over - from) * (1 - (1 - u) ^ 4)
	end
	local u = (t - run) / Roulette.SETTLE
	return to + over * (1 - u * u * (3 - 2 * u))
end

-- Pegs passed (one per wedge edge): a click whenever this changes.
function Roulette.peg(angle: number, n: number): number
	return math.floor(angle / Roulette.slice(n))
end

-- Whether a click may sound now, `last` seconds being the previous audible click.
function Roulette.audible(now: number, last: number?): boolean
	return last == nil or now - last >= Roulette.MIN_TICK
end

-- The needle's knock-back `since` seconds after a peg: -FLICK at the hit, back to 0.
function Roulette.flick(since: number): number
	local u = since / Roulette.FLICK_TIME
	return if u >= 1 or u < 0 then 0 else -Roulette.FLICK * (1 - u) * (1 - u)
end

export type Mode = "idle" | "spin" | "win" | "still"

-- Is rim bulb `i` (1..BULBS) lit on chase step `beat`? "still" is the reduced-motion rim:
-- every other bulb, never moving.
function Roulette.lit(i: number, beat: number, mode: Mode): boolean
	if mode == "win" then
		return (beat + i) % 2 == 0 or beat % 4 < 2
	elseif mode == "spin" then
		return (i + beat) % 3 == 0
	elseif mode == "idle" then
		return (i + beat) % 4 == 0
	end
	return i % 2 == 0
end

-- Wedge colours from the paper-craft tokens: a cycle of six, with the top prize in premium
-- gold so the jackpot reads at a glance (its word says so too, never colour alone).
local CYCLE = { "sky", "accent", "buy", "skyDeep", "close", "kraft" }
function Roulette.colours(tokens: { [string]: string }, n: number): { string }
	local out = {}
	for i = 1, n do
		out[i] = if i == n then tokens.premium else tokens[CYCLE[(i - 1) % #CYCLE + 1]]
	end
	return out
end

-- The free-spin timer's fill (0..1) toward the next spin from SpinLeft (seconds of play left,
-- 0 = ready, -1 or nil = all spent today), and the peak `left` seen since the last spin, which
-- the caller keeps. Reads the server's number only; it never runs a clock of its own.
function Roulette.progress(left: number?, peak: number?): (number?, number?)
	if left == nil or left < 0 then
		return nil, nil
	elseif left == 0 then
		return 1, nil
	end
	local l = left :: number -- refined above: a positive count of seconds
	local top = math.max(peak or 0, l)
	return 1 - l / top, top
end

return table.freeze(Roulette)
