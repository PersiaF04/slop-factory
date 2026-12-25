--!strict
-- Gameplay footage for promo renders (#329): each clip slot a plan names (`peak`, `hook-1`,
-- `moment-2`, ...) is recorded as games/<slug>/captures/<slot>.mp4 (docs/capture.md).
-- Found files are copied into tools/trailer/public/ and named in the plan's `clips`, so the
-- composition plays them; a missing slot renders the themed gradient instead.
local fs = require("@lune/fs")

local Captures = {}

Captures.PUBLIC = "tools/trailer/public"

function Captures.dir(slug: string): string
	return `games/{slug}/captures`
end

-- Sorted, unique clip slots named by the plans' shots.
function Captures.slots(plans: { any }): { string }
	local seen, slots = {}, {}
	for _, plan in plans do
		for _, shot in plan.shots do
			if shot.clip and not seen[shot.clip] then
				seen[shot.clip] = true
				table.insert(slots, shot.clip)
			end
		end
	end
	table.sort(slots)
	return slots
end

-- Splits the slots into found (slot -> file name) and missing, from `dir`.
function Captures.check(dir: string, slots: { string }): ({ [string]: string }, { string })
	local found, missing = {}, {}
	for _, slot in slots do
		if fs.isFile(`{dir}/{slot}.mp4`) then
			found[slot] = `{slot}.mp4`
		else
			table.insert(missing, slot)
		end
	end
	return found, missing
end

-- Copies the found footage into `public` and names it in every plan; returns the missing slots.
function Captures.attach(plans: { any }, dir: string, public: string?): { string }
	local found, missing = Captures.check(dir, Captures.slots(plans))
	local out = public or Captures.PUBLIC
	if next(found) then
		fs.writeDir(out)
	end
	for slot, file in found do
		fs.copy(`{dir}/{file}`, `{out}/{file}`, true)
	end
	for _, plan in plans do
		plan.clips = table.clone(found)
	end
	return missing
end

return Captures
