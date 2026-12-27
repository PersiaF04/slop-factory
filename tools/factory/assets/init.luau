-- `factory assets`: makes a game's icon, thumbnail and SFX, uploads them through Open Cloud
-- and writes the asset ids back into the spec. Without keys it runs offline: every id is
-- the placeholder 0, so CI and forks work. Keys come only from the environment.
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

-- Returns { icon = id, thumbnail = id, sfx = { [key] = id } }.
function Assets.make(spec: any, env: Env, request: (any) -> any): any
	local plan = Plan.build(spec)
	local ids = { sfx = {} }
	local creator = if env.ROBLOX_CREATOR_GROUP_ID
		then { groupId = env.ROBLOX_CREATOR_GROUP_ID }
		else { userId = env.ROBLOX_CREATOR_USER_ID }
	local online = env.ROBLOX_OPEN_CLOUD_KEY
		and (env.ROBLOX_CREATOR_GROUP_ID or env.ROBLOX_CREATOR_USER_ID)
	local cloud = online
		and OpenCloud.new({
			apiKey = env.ROBLOX_OPEN_CLOUD_KEY :: string,
			creator = creator,
			request = request,
		})
	local sfx = online
		and env.ELEVENLABS_API_KEY
		and ElevenLabs.new(env.ELEVENLABS_API_KEY :: string, request)

	for _, image in plan.images do
		local paper = PAPER_ART[image.key] -- the shared paper art, in the Theme's paper colours
		local base = PaperTheme.base
		local content = if paper
			then paper(image.width, image.height, base.paper, base.kraft, base.ink)
			else Png.themeArt(image.width, image.height, spec.theme.primary, spec.theme.accent)
		ids[image.key] = if cloud
			then cloud.upload({
				assetType = "Decal",
				displayName = `{spec.name} {image.key}`,
				description = `{image.key} for {spec.name}`,
				fileName = `{image.key}.png`,
				contentType = "image/png",
				content = content,
			})
			else 0
	end
	for _, sound in plan.sounds do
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
