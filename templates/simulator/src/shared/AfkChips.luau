--!strict
-- The AFK island HUD's pure rules (#1190): the earnings-rate chip's per-minute figure, which
-- the server publishes as the AfkRate attribute (the client only shows it), and the session
-- timer's clock face. No engine types, so Lune specs check both.
local AfkChips = {}

-- Whole trains a minute at `rate` trains a second scaled by `gain`; 0 once the visit's paid
-- trickle seconds reach `cap`, when the cloud stops paying and the chip says so.
function AfkChips.perMinute(rate: number, gain: number, paid: number, cap: number): number
	if paid >= cap or gain <= 0 then
		return 0
	end
	return math.floor(rate * gain * 60 + 1e-9) -- the epsilon forgives 0.1's float drift
end

-- "m:ss" under an hour, "h:mm:ss" past it; negatives and fractions floor to whole seconds.
function AfkChips.timer(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s // 60) % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s % 60)
	end
	return string.format("%d:%02d", m, s % 60)
end

return table.freeze(AfkChips)
