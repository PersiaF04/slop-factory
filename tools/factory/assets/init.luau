-- `factory assets`: makes a game's icon, thumbnail and SFX, uploads them through Open Cloud
-- and writes the asset ids back into the spec. Without keys it runs offline: every id is
-- the placeholder 0, so CI and forks work. Ids already in the spec are kept, so a rerun only
-- uploads what is missing (#1568). Keys come only from the environment.
local Png = require("./png")
local ElevenLabs = require("./elevenlabs")
local OpenCloud = require("./opencloud")
local Plan = require("./plan")
local PaperTheme = require("../../../templates/simulator/src/shared/Theme")

local Assets = {}

-- Images drawn in paper colours rather than the game's theme, by plan key.
local PAPER_ART = { paperPanel = Png.tornPaper, paperCloud = Png.paperCloud }

Assets.MARKER = "# Asset ids written by `factory assets`; regenerate instead of editing."

export type Env = { [string]: string? }

-- Whether `id` is a real uploaded asset id rather than the offline placeholder 0.
local function uploaded(id: any): boolean
	return type(id) == "number" and id > 0
end

-- The image for a plan key, drawn only when it is uploaded: paper art in the Theme's paper
-- colours, the kite scene for a simulator's icon and thumbnail, else the gradient theme art.
local function draw(spec: any, image: any): string
	local base, paper = PaperTheme.base, PAPER_ART[image.key]
	if paper then
		return paper(image.width, image.height, base.paper, base.kraft, base.ink)
	elseif spec.template == "simulator" then
		return Png.kiteArt(image.width, image.height, spec.theme.primary, spec.theme.accent, base)
	end
	return Png.themeArt(image.width, image.height, spec.theme.primary, spec.theme.accent)
end

-- Returns { icon = id, thumbnail = id, sfx = { [key] = id } }. Ids the spec already has are
-- kept, never uploaded again, and so are keys the plan no longer lists (hand-made SFX).
-- `art(key)` returns the committed art/store/<key>.png, which wins over a drawing; a scene
-- image without one stays 0 (or keeps its id) until its art is committed. `sleep` (task.wait
-- in the CLI) spaces out the operation polls; without it they run back to back (tests).
function Assets.make(
	spec: any,
	env: Env,
	request: (any) -> any,
	art: ((string) -> string?)?,
	sleep: ((number) -> ())?
): any
	local plan = Plan.build(spec)
	local ids = table.clone(spec.assets or {})
	ids.sfx = table.clone(ids.sfx or {})
	local creator = if env.ROBLOX_CREATOR_GROUP_ID
		then { groupId = tonumber(env.ROBLOX_CREATOR_GROUP_ID) }
		else { userId = tonumber(env.ROBLOX_CREATOR_USER_ID) }
	local online = env.ROBLOX_OPEN_CLOUD_KEY
		and (env.ROBLOX_CREATOR_GROUP_ID or env.ROBLOX_CREATOR_USER_ID)
	local cloud = online
		and OpenCloud.new({
			apiKey = env.ROBLOX_OPEN_CLOUD_KEY :: string,
			creator = creator,
			request = request,
			sleep = sleep,
			maxPolls = if sleep then 60 else nil, -- a minute for audio moderation to finish
		})
	local sfx = online
		and env.ELEVENLABS_API_KEY
		and ElevenLabs.new(env.ELEVENLABS_API_KEY :: string, request)

	for _, image in plan.images do
		local file = art and art(image.key)
		if not uploaded(ids[image.key]) and (file or not image.scene) then
			ids[image.key] = if cloud
				then cloud.upload({
					-- Image, not Decal: texture properties only load image ids.
					assetType = "Image",
					displayName = `{spec.name} {image.key}`,
					description = `{image.key} for {spec.name}`,
					fileName = `{image.key}.png`,
					contentType = "image/png",
					content = file or draw(spec, image),
				})
				else 0
		end
	end
	for _, sound in plan.sounds do
		if not uploaded(ids.sfx[sound.key]) then
			ids.sfx[sound.key] = if sfx and cloud
				then cloud.upload({
					assetType = "Audio",
					displayName = `{spec.name} {sound.key}`,
					description = sound.prompt,
					fileName = `{sound.key}.mp3`,
					contentType = "audio/mpeg",
					content = sfx.generate(sound.prompt, sound.seconds),
				})
				else 0
		end
	end
	return ids
end

-- Replaces the generated `assets:` block at the end of the spec text (or appends one).
function Assets.writeBack(specText: string, ids: any): string
	local start = string.find(specText, Assets.MARKER, 1, true)
	local base = if start then string.sub(specText, 1, start - 1) else specText .. "\n"
	local keys, images = {}, {}
	for key in ids.sfx do
		table.insert(keys, key)
	end
	for key in ids do
		if key ~= "sfx" then
			table.insert(images, key)
		end
	end
	table.sort(keys)
	table.sort(images)
	local lines = { Assets.MARKER, "assets:" }
	for _, key in images do
		table.insert(lines, `  {key}: {ids[key]}`)
	end
	table.insert(lines, "  sfx:")
	for _, key in keys do
		table.insert(lines, `    {key}: {ids.sfx[key]}`)
	end
	return string.gsub(base, "\n+$", "\n\n") .. table.concat(lines, "\n") .. "\n"
end

return Assets
