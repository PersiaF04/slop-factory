--!strict
-- When the Sky Obby's first-climb hint shows (#1756 playtest: "stays up far too long"): only
-- on the first guided run this session, from its first step for at most SHOW seconds or until
-- the first checkpoint is taken (the script's last step, the chest's, is never shown), then
-- one fade, and never again — not for the rest of that climb, nor on a later run. Pure: the
-- gate reads its clock through `now`, so a spec times it.
local ObbyHint = {}

ObbyHint.SHOW = 6 -- seconds at most, from the hint's first frame
ObbyHint.FADE = 0.5

export type Verdict = "show" | "fade" | "hide"

-- A gate fed each TutorialSync step (nil when no obby run is guided). "fade" comes once.
function ObbyHint.new(now: () -> number): (step: any?) -> Verdict
	local first: number?, over = nil, false
	return function(step: any?): Verdict
		if over then
			return "hide"
		end
		if not step then -- the run ended before the hint ran out: that was its one showing
			over = first ~= nil
			return if over then "fade" else "hide"
		end
		first = first or now()
		local passed = step.index ~= nil and step.of ~= nil and step.index >= step.of
		if passed or now() - (first :: number) >= ObbyHint.SHOW then
			over = true
			return "fade"
		end
		return "show"
	end
end

return table.freeze(ObbyHint)
