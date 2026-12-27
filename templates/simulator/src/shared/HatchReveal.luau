--!strict
-- HatchReveal (#1140, part of the #1131 UI upgrade): the critter hatch reveal's pure rules.
-- The SERVER has already granted the critters by the time a reveal starts (InventorySync); this
-- only plans how the client shows them: enter -> brood -> wobble (swings that come faster and
-- faster, more of them for a rarer critter) -> the paper shell tears -> reveal -> hold ->
-- dismiss. Timings come from client/ui/Motion's HATCH presets, passed in.
--
--   local beats = HatchReveal.timeline(Motion.HATCH, rank, top, { fast = fast, gated = gated })
--   local at = HatchReveal.skip(beats, elapsed)     -- a tap: jump to the reveal, or dismiss
--   local cols, rows = HatchReveal.grid(3, portrait) -- a Fast Hatch's three on one card
local HatchReveal = {}

HatchReveal.WOBBLE = table.freeze({ min = 2, max = 6, decay = 0.72 }) -- swings, and their speed-up
HatchReveal.HOLD_STEP = 0.25 -- each rarity tier above the commonest holds 25% longer
HatchReveal.FAST = 0.5 -- Fast Hatch halves every beat (Rules.HATCH.fast)
HatchReveal.GRID = table.freeze({ wide = 5, tall = 3, max = 9 }) -- columns, and cells a card

export type Beat = { phase: string, at: number, seconds: number }
export type Presets = { [string]: { time: number } }

-- The wobble swings' lengths for rarity `rank` of `top` (1 is the commonest): a common egg
-- rocks twice, the rarest six times, each swing `decay` times the one before.
function HatchReveal.wobbles(swing: number, rank: number, top: number): { number }
	local w = HatchReveal.WOBBLE
	local extra = if top > 1 then (rank - 1) / (top - 1) else 0
	local count = math.clamp(w.min + math.floor(extra * (w.max - w.min) + 0.5), w.min, w.max)
	local list = {}
	for i = 1, count do
		list[i] = swing * w.decay ^ (i - 1)
	end
	return list
end

-- The reveal's beats with their start times in seconds. `gated` (reduced motion, Effects Lite)
-- drops the build-up: the critter is shown at once and held just as long, so it stays readable.
function HatchReveal.timeline(
	presets: Presets,
	rank: number,
	top: number,
	opts: { fast: boolean?, gated: boolean? }
): { Beat }
	local scale = if opts.fast then HatchReveal.FAST else 1
	local beats, at = {}, 0
	local function add(phase: string, seconds: number)
		table.insert(beats, { phase = phase, at = at, seconds = seconds * scale })
		at += seconds * scale
	end
	if not opts.gated then
		add("enter", presets.burst.time)
		add("anticipate", presets.brood.time)
		local swings = 0
		for _, s in HatchReveal.wobbles(presets.rock.time, rank, top) do
			swings += s
		end
		add("wobble", swings)
		add("tear", presets.tear.time)
		add("reveal", presets.burst.time)
	else
		add("reveal", 0)
	end
	add("hold", presets.linger.time * (1 + HatchReveal.HOLD_STEP * math.max(0, rank - 1)))
	add("dismiss", 0)
	return beats
end

-- The beat playing at `elapsed` seconds (the last one once it is over).
function HatchReveal.phaseAt(beats: { Beat }, elapsed: number): Beat
	for i = #beats, 1, -1 do
		if elapsed >= beats[i].at then
			return beats[i]
		end
	end
	return beats[1]
end

-- Where a tap at `elapsed` jumps: before the reveal, straight to it; once the critter shows,
-- to the dismiss. Returns the new elapsed time.
function HatchReveal.skip(beats: { Beat }, elapsed: number): number
	local target = "reveal"
	for _, beat in beats do
		if beat.phase == "reveal" and elapsed >= beat.at then
			target = "dismiss"
		end
	end
	for _, beat in beats do
		if beat.phase == target then
			return math.max(elapsed, beat.at)
		end
	end
	return elapsed
end

-- Columns and rows for `n` critters on one card: up to 5 wide on a landscape screen, 3 on a
-- portrait phone, never more than GRID.max cells.
function HatchReveal.grid(n: number, portrait: boolean): (number, number)
	local g = HatchReveal.GRID
	local count = math.clamp(n, 1, g.max)
	local cols = math.min(count, if portrait then g.tall else g.wide)
	return cols, math.ceil(count / cols)
end

return table.freeze(HatchReveal)
