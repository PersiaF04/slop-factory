--!strict
-- Where a game's gameplay footage lives (#329): `games/<slug>/captures/<slot>.mp4`, one file per
-- clip slot a plan's shots name (`peak`, `hook-1`, `moment-1`, ...). `attach` copies the files it
-- finds into tools/trailer/public/ and names them in each plan's `clips`, which the Remotion
-- composition plays behind the shot; a slot with no file keeps the gradient.
local fs = require("@lune/fs")

local Captures = {}

Captures.ROOT = "games"
Captures.PUBLIC = "tools/trailer/public"

-- The one file git keeps in a captures folder (.gitignore drops the footage itself).
Captures.README = "# Gameplay footage\n\n"
	.. "Save Studio recordings here as `<slot>.mp4` (`peak`, `hook-1`, `moment-1`, ...): see docs/capture.md.\n"
	.. "Git ignores every file in this folder except this README, so footage never lands in the repo.\n"

-- Writes `games/<slug>/captures/README.md` under `root` unless it is already there.
function Captures.ensure(slug: string, root: string?): string
	local folder = `{root or Captures.ROOT}/{slug}/captures`
	if not fs.isDir(folder) then
		fs.writeDir(folder)
	end
	if not fs.isFile(`{folder}/README.md`) then
		fs.writeFile(`{folder}/README.md`, Captures.README)
	end
	return folder
end

function Captures.path(slug: string, slot: string, root: string?): string
	return `{root or Captures.ROOT}/{slug}/captures/{slot}.mp4`
end

-- Every distinct slot the plans' shots name, in first-use order.
function Captures.slots(plans: { any }): { string }
	local slots, seen = {}, {}
	for _, plan in plans do
		for _, shot in plan.shots do
			if shot.clip and not seen[shot.clip] then
				seen[shot.clip] = true
				table.insert(slots, shot.clip)
			end
		end
	end
	return slots
end

-- Copies each found slot once to `<public>/<slug>-<slot>.mp4` and maps it in every plan's
-- `clips`. Returns the slots with no footage.
function Captures.attach(plans: { any }, slug: string, root: string?, public: string?): { string }
	local out, missing, found = public or Captures.PUBLIC, {}, {}
	for _, slot in Captures.slots(plans) do
		local source = Captures.path(slug, slot, root)
		if fs.isFile(source) then
			found[slot] = `{slug}-{slot}.mp4`
			if not fs.isDir(out) then
				fs.writeDir(out)
			end
			fs.copy(source, `{out}/{found[slot]}`, true)
		else
			table.insert(missing, slot)
		end
	end
	for _, plan in plans do
		for _, shot in plan.shots do
			if shot.clip and found[shot.clip] then
				plan.clips = plan.clips or {}
				plan.clips[shot.clip] = found[shot.clip]
			end
		end
	end
	return missing
end

return Captures
