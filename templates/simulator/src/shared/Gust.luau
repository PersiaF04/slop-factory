--!strict
-- Gust Riding (#852 lane A): Train becomes hold-to-pull the kite string. Wind gusts pass on a
-- schedule both sides compute from the server clock and a per-server seed, so the client draws
-- the ribbons without any per-frame remote. Releasing as a gust passes is a Perfect Pull: x3,
-- and each Perfect in a row adds x1 up to x10. Any other release still pays x1, so nobody fails.
-- The server judges a release by its own receive time, never a time the client sends. Each gust
-- pays one pull, the first judged against it, so mashing short pulls can't out-earn timing.

local Gust = {}

export type Tuning = {
	period: number, -- seconds between gust slots
	spread: number, -- 0..1: how far into its slot a gust may drift, so the rhythm isn't a metronome
	early: number, -- seconds before a gust that a release still counts as Perfect
	late: number, -- seconds after it; wider than early to absorb the client-to-server trip
	minHold: number, -- a shorter pull is a twitch, not a pull: it pays nothing
	perfect: number, -- the first Perfect Pull's multiplier
	maxMult: number, -- the Perfect combo's cap
}

export type State = { holdAt: number?, combo: number, paid: number? } -- paid: the last gust that paid

export type Pull = { pays: boolean, perfect: boolean, mult: number, combo: number }

Gust.TUNING = {
	period = 4,
	spread = 0.5,
	early = 0.25,
	late = 0.45,
	minHold = 0.25,
	perfect = 3,
	maxMult = 10,
} :: Tuning

-- When gust `n` passes: the start of its slot plus a drift that is the same on every machine.
function Gust.at(n: number, seed: number, tuning: Tuning?): number
	local t = tuning or Gust.TUNING
	local drift = ((n * 7919 + seed * 104729) % 997) / 997
	return (n + drift * t.spread) * t.period
end

-- The pass time of the gust nearest `now`.
function Gust.nearest(now: number, seed: number, tuning: Tuning?): number
	local t = tuning or Gust.TUNING
	local slot = math.floor(now / t.period)
	local best = Gust.at(slot, seed, t)
	for _, n in { slot - 1, slot + 1 } do
		local at = Gust.at(n, seed, t)
		if math.abs(at - now) < math.abs(best - now) then
			best = at
		end
	end
	return best
end

-- What the client shows (#852 lane B): the next gust's pass time, how far the wait for it has
-- run (0 just after a gust, 1 as it arrives), and whether a release now lands in its Perfect
-- window. Display only: the server still judges every release on its own clock.
export type Cue = { next: number, progress: number, perfect: boolean }
function Gust.cue(now: number, seed: number, tuning: Tuning?): Cue
	local t = tuning or Gust.TUNING
	local slot = math.floor(now / t.period)
	local prev, next = Gust.at(slot - 1, seed, t), Gust.at(slot, seed, t)
	if next <= now then -- this slot's gust has passed: wait for the following one
		prev, next = next, Gust.at(slot + 1, seed, t)
	end
	local offset = now - Gust.nearest(now, seed, t)
	local progress = math.clamp((now - prev) / (next - prev), 0, 1)
	return { next = next, progress = progress, perfect = offset >= -t.early and offset <= t.late }
end

-- Where a gust's ribbon is on its sweep across the sky (#852 lane B): -1 as it comes in, 0 right
-- overhead as the gust passes (the Perfect moment), 1 as it leaves, or nil with no gust near.
-- Each side lasts half the shortest gap between two gusts, so two ribbons never overlap.
function Gust.ribbon(now: number, seed: number, tuning: Tuning?): number?
	local t = tuning or Gust.TUNING
	local half = t.period * (1 - t.spread) / 2
	local phase = (now - Gust.nearest(now, seed, t)) / half
	return if math.abs(phase) <= 1 then phase else nil
end

-- The Perfect burst for the `combo`-th Perfect in a row (#852 lane B): its multiplier, as the
-- server pays it, a Feedback kind that grows to a wow at the cap, and a pitch that rises from
-- the preset's (1) at the first Perfect evenly to half an octave (about 1.41) at the cap.
function Gust.burst(combo: number, tuning: Tuning?): { mult: number, kind: string, pitch: number }
	local t = tuning or Gust.TUNING
	local mult = math.min(t.perfect + combo - 1, t.maxMult)
	local climb = (mult - t.perfect) / math.max(t.maxMult - t.perfect, 1)
	local kind = if mult >= t.maxMult then "wow" else "reward"
	return { mult = mult, kind = kind, pitch = 2 ^ (climb / 2) }
end

-- The screen-edge wind burst for the `combo`-th Perfect in a row (#852 lane B): a white rim around
-- the screen, as thick as `width` of the short side, fading out over `seconds`. It widens with
-- the multiplier, from a thin rim at the first Perfect to its widest at the cap, and is off
-- (nil) when the player has reduced motion.
function Gust.edge(
	combo: number,
	reducedMotion: boolean,
	tuning: Tuning?
): { width: number, seconds: number }?
	if reducedMotion then
		return nil
	end
	local t = tuning or Gust.TUNING
	local climb = (Gust.burst(combo, t).mult - t.perfect) / math.max(t.maxMult - t.perfect, 1)
	return { width = 0.02 + 0.04 * climb, seconds = 0.35 + 0.25 * climb }
end

function Gust.new(): State
	return { holdAt = nil, combo = 0, paid = nil }
end

-- The player starts pulling. A second hold before a release restarts the pull.
function Gust.hold(state: State, now: number)
	state.holdAt = now
end

-- The player lets go: judge it against the nearest gust. A release without a hold, or after a
-- too-short hold, or a second pull against a gust that already paid, pays nothing (so mashing
-- can't farm Train taps) and keeps the combo.
function Gust.release(state: State, now: number, seed: number, tuning: Tuning?): Pull
	local t = tuning or Gust.TUNING
	local holdAt = state.holdAt
	state.holdAt = nil
	if holdAt == nil or now - holdAt < t.minHold then
		return { pays = false, perfect = false, mult = 0, combo = state.combo }
	end
	local gust = Gust.nearest(now, seed, t)
	if state.paid == gust then
		return { pays = false, perfect = false, mult = 0, combo = state.combo }
	end
	state.paid = gust
	local offset = now - gust
	if offset >= -t.early and offset <= t.late then
		state.combo += 1
		local mult = Gust.burst(state.combo, t).mult
		return { pays = true, perfect = true, mult = mult, combo = state.combo }
	end
	state.combo = 0
	return { pays = true, perfect = false, mult = 1, combo = 0 }
end

return Gust
