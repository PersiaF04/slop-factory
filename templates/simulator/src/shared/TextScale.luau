--!strict
-- TextScale (#1196): the player's Text size setting (100 / 125 / 150 %, Accessibility's
-- textScale) applied to every HUD and panel label. Pure, so a Lune spec checks it; the client's
-- ui/TextScale walks the layers and feeds each label's own base size through here. At 100 %
-- nothing moves, so the layout the phone specs check is the one players get by default.
--
--   label.TextSize = TextScale.size(base, settings.textScale)
--   constraint.MinTextSize, constraint.MaxTextSize = TextScale.bounds(min, max, scale)

local TextScale = {}

-- The readable floor a TextScaled label is lifted to, before the player's scale (AGENTS.md).
TextScale.FLOOR = 14

-- A fixed-size label's TextSize at `scale`: its base at 100 %, rounded up from there.
function TextScale.size(base: number, scale: number): number
	if scale <= 1 then
		return base
	end
	return math.floor(base * scale + 0.5)
end

-- A TextScaled label's UITextSizeConstraint at `scale`: the box still decides the size, but
-- never under the readable floor at the player's scale, and the ceiling never under the floor.
function TextScale.bounds(min: number, max: number, scale: number): (number, number)
	if scale <= 1 then
		return min, max
	end
	local floor = math.max(min, TextScale.size(TextScale.FLOOR, scale))
	return floor, math.max(max, floor)
end

return table.freeze(TextScale)
