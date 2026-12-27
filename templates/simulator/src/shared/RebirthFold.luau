--!strict
-- RebirthFold (#1145, change 14 of #1131): the pure rules of the rebirth ceremony. The server
-- resets the run and raises the Rebirths attribute; the client only reacts. The screen folds
-- shut like a sheet of paper while the reset lands behind it, a stamp shows the new
-- multiplier, then the sheet unfolds onto the fresh run. plan() turns a climb into what the
-- stamp says; shouldPlay() keeps a save load or a place hop from celebrating: only a rebirth
-- the player just asked for. Require-free, so Lune specs load it as is.

local RebirthFold = {}

-- Player-facing strings (the HardcodedUi gate, #156): one table so it can be translated.
RebirthFold.TEXT = table.freeze({
	kicker = "Rebirth %d!", -- over the stamp: how many rebirths the player has now
	stamp = "x%s", -- the stamp itself: the new rebirth multiplier
	line = "%s earned x%s", -- under it, what that multiplier applies to
	perk = "New: %s", -- a rebirth perk rung reached by this climb (RebirthPerks)
	skip = "Skip", -- the Actions title (its touch target is the whole sheet)
})

-- Seconds from the start of each beat: the halves fold shut, the stamp slams (with a small
-- camera punch) when they meet, the line and perk land, then the sheet unfolds. Under 2.2 s.
RebirthFold.BEATS = table.freeze({
	fold = 0,
	stamp = 0.34, -- just after Motion.REBIRTH.fold (0.32): the halves have met
	line = 0.56,
	unfold = 1.7,
	done = 2.1, -- unfold + Motion.REBIRTH.unfold, rounded up
})
-- Reduced motion or Lite: no fold, punch or slam; a still sheet held long enough to read.
RebirthFold.STILL_HOLD = 1.6
-- A rebirth only celebrates within this many seconds of the player's own Rebirth ask.
RebirthFold.ASK_WINDOW = 5
RebirthFold.PUNCH = 3 -- degrees of FOV punch as the stamp lands (CameraFx caps stacks)
RebirthFold.TILT = -12 -- degrees: the stamp lands askew, like a hand stamp

export type Plan = {
	rebirths: number,
	kicker: string,
	stamp: string,
	line: string,
	perk: string?,
}

-- Whether Rebirths moving from `from` to `to` is the player's own rebirth (asked at
-- `askedAt`, nil when never) rather than the attribute's first load or a save load.
function RebirthFold.shouldPlay(from: number?, to: number?, askedAt: number?, now: number): boolean
	return from ~= nil
		and to ~= nil
		and to > from
		and askedAt ~= nil
		and now - askedAt <= RebirthFold.ASK_WINDOW
end

-- The ceremony for reaching `to` rebirths: `multiplier` is the new total already formatted
-- (Rules.times of Rules.rebirthMultiplier), `currency` what it multiplies and `perk` the
-- title of a RebirthPerks rung reached on this climb, if any.
function RebirthFold.plan(
	o: { to: number, multiplier: string, currency: string, perk: string? }
): Plan
	local T = RebirthFold.TEXT
	return {
		rebirths = o.to,
		kicker = string.format(T.kicker, o.to),
		stamp = string.format(T.stamp, o.multiplier),
		line = string.format(T.line, o.currency, o.multiplier),
		perk = if o.perk then string.format(T.perk, o.perk) else nil,
	}
end

-- The newest spec perk rung (`rebirth.perks`, each { at, ... }) a climb from `from` to `to`
-- rebirths reached, or nil; the caller words it (Rules.perkLine).
function RebirthFold.rung(config: any, from: number, to: number): any?
	local found = nil
	for _, r in (config.rebirth and config.rebirth.perks) or {} do
		found = if r.at > from and r.at <= to then r else found
	end
	return found
end

return table.freeze(RebirthFold)
