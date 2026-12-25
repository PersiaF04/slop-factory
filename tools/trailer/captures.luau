-- Where a game's gameplay footage lives: games/<slug>/captures/<slot>.mp4, one file per clip slot
-- a plan names (`peak`, `hook-1`, `moment-2`, ...). Shared by the trailer CLI, the series CLI and
-- the footage check; a slot with no file is left out, so rendering falls back to the gradient.
local fs = require("@lune/fs")

local Captures = {}

export type Plan = { shots: { { clip: string? } }, clips: { [string]: string }? }

function Captures.dir(slug: string, root: string?): string
	return `{root or "games"}/{slug}/captures`
end

-- The distinct clip slots the plans need, sorted.
function Captures.slots(plans: { Plan }): { string }
	local seen, list = {}, {}
	for _, plan in plans do
		for _, shot in plan.shots do
			if shot.clip and not seen[shot.clip] then
				seen[shot.clip] = true
				table.insert(list, shot.clip)
			end
		end
	end
	table.sort(list)
	return list
end

-- Splits slots into found (slot -> file path) and missing (sorted list).
function Captures.find(slug: string, slots: { string }, root: string?)
	local found: { [string]: string }, missing = {}, {}
	for _, slot in slots do
		local path = `{Captures.dir(slug, root)}/{slot}.mp4`
		if fs.isFile(path) then
			found[slot] = path
		else
			table.insert(missing, slot)
		end
	end
	return found, missing
end

-- Copies each found file into the render's public folder and names it in every plan's `clips`.
-- Returns the missing slots.
function Captures.stage(slug: string, plans: { Plan }, root: string?, public: string?): { string }
	local found, missing = Captures.find(slug, Captures.slots(plans), root)
	local out = public or "tools/trailer/public"
	if next(found) then
		fs.writeDir(out)
	end
	local names = {}
	for slot, path in found do
		fs.writeFile(`{out}/{slot}.mp4`, fs.readFile(path))
		names[slot] = `{slot}.mp4`
	end
	for _, plan in plans do
		if next(names) then
			plan.clips = names
		end
	end
	return missing
end

return Captures
