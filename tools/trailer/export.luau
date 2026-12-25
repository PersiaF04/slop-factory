--!strict
-- Per-platform posting manifests for a clip series: which variants fit the platform's length
-- limit, the cover frame, title, caption and hashtags, and the AI-generated-content flag each
-- platform asks for (our voice-overs are synthetic), and an attribution code plus deep link
-- per post (attribution.luau). Nothing here posts anything.
local Attribution = require("./attribution")
local Clips = require("./clips")
local Tier = require("./tier")

export type Post = {
	file: string,
	cover: number,
	title: string,
	caption: string,
	hashtags: { string },
	aiGenerated: boolean,
	audience: any, -- the tier's platform setting (tools/trailer/tier.luau)
	code: string,
	link: string?,
}

-- Upper length limits in seconds, title limits in characters, and each platform's own tag.
local PLATFORMS = {
	tiktok = { maxSeconds = 600, titleChars = 150, tag = "#roblox" },
	reels = { maxSeconds = 180, titleChars = 125, tag = "#reels" },
	shorts = { maxSeconds = 180, titleChars = 100, tag = "#shorts" },
}

local Export = {}
Export.PLATFORMS = PLATFORMS

local function slugTag(name: string): string
	return "#" .. string.lower((string.gsub(name, "[^%w]", "")))
end

-- Returns { [platform] = { Post } } for every variant of every clip in the spec's series, or
-- only of the clip ids in `keep` (the laugh test's survivors) when given.
function Export.manifests(spec: any, keep: { string }?): { [string]: { Post } }
	local out = {}
	local _, tier = Tier.of(spec)
	for platform, rules in PLATFORMS do
		local posts = {}
		for n, clip in Clips.build(spec) do
			if keep and not table.find(keep, clip.id) then
				continue
			end
			for _, variant in Clips.variants(spec, clip, n) do
				local plan = variant.plan
				if plan.durationInFrames / plan.fps <= rules.maxSeconds then
					local hook = plan.shots[1].text
					local hashtags = { slugTag(spec.name), "#roblox" }
					if not table.find(hashtags, rules.tag) then
						table.insert(hashtags, rules.tag)
					end
					local code = Attribution.code(platform, variant.id)
					local link = Attribution.link(spec, code)
					-- The search line stays: links in captions are not clickable everywhere.
					local lines = { hook, plan.search }
					if tier.caption then
						table.insert(lines, tier.caption)
					end
					if link then
						table.insert(lines, link)
					end
					table.insert(lines, table.concat(hashtags, " "))
					table.insert(posts, {
						file = `{variant.id}.mp4`,
						-- The payoff's first beat, 15 frames in, is the most telling still.
						cover = plan.shots[math.max(1, #plan.shots - 1)].from + 15,
						title = string.sub(`{hook} | {spec.name}`, 1, rules.titleChars),
						caption = table.concat(lines, "\n"),
						hashtags = hashtags,
						aiGenerated = true,
						audience = Tier.settings(spec, platform),
						code = code,
						link = link,
					})
				end
			end
		end
		out[platform] = posts
	end
	return out
end

return Export
