--!strict
-- KiteSail (#1136): the pure rules behind client/ui/KiteButton. Which tap cue it plays, how a
-- disabled kite loses its hue, and where the dashes of its disabled outline sit.
--
--   sfx.play(KiteSail.cue(sfx.has))          -- the paper crinkle once the game has one
--   local r, g, b = KiteSail.grey(c.R, c.G, c.B, KiteSail.GREY)
--   for _, dash in KiteSail.dashes(KiteSail.DASHES, KiteSail.DASH) do ... end

local KiteSail = {}

KiteSail.CUE = "crinkle" -- the paper-crinkle tap (tools/factory/assets/plan); "click" until then
KiteSail.GREY = 0.8 -- how far a disabled kite's colours fall toward their own grey
KiteSail.DASHES = 3 -- dashes per diamond edge on the disabled outline
KiteSail.DASH = 0.55 -- each dash's share of its slot along the edge: the rest is gap
KiteSail.FADE = 0.45 -- a disabled label's text transparency

function KiteSail.cue(has: (string) -> boolean): string
	return if has(KiteSail.CUE) then KiteSail.CUE else "click"
end

-- r, g, b (0..1) pulled toward their luma by f (0..1): brightness stays, the hue drains away.
function KiteSail.grey(r: number, g: number, b: number, f: number): (number, number, number)
	local y = 0.299 * r + 0.587 * g + 0.114 * b
	return r + (y - r) * f, g + (y - g) * f, b + (y - b) * f
end

export type Dash = { x: number, y: number, w: number, h: number }

-- The dashed outline of the kite's square before its 45 degree turn, in its own Scale: `n`
-- dashes per edge, each centred at (x, y), `w` or `h` long along the edge (0 across it: the
-- stroke's thickness). Dashes sit centred in their slots, so every corner is a gap.
function KiteSail.dashes(n: number, dash: number): { Dash }
	local out = {}
	for i = 1, n do
		local at, len = (i - 0.5) / n, dash / n
		table.insert(out, { x = at, y = 0, w = len, h = 0 })
		table.insert(out, { x = 1, y = at, w = 0, h = len })
		table.insert(out, { x = at, y = 1, w = len, h = 0 })
		table.insert(out, { x = 0, y = at, w = 0, h = len })
	end
	return out
end

return table.freeze(KiteSail)
