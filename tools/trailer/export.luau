--!strict
-- Per-platform posting manifests for a clip series: which variants fit the platform's length
-- limit, the cover frame, title, caption and hashtags, and the AI-generated-content flag each
-- platform asks for (our voice-overs are synthetic), and an attribution code plus deep link
-- per post (attribution.luau). A spec with `promo.paid` marks every post as a paid partnership:
-- an in-video "Ad" overlay, #ad first in the caption and hashtags, and the platform's
-- paid-partnership flag; `Export.compliance` names any paid post missing one, and post.luau
-- refuses to post it (growth research rec 19). Nothing here posts anything.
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
	paidPartnership: boolean,
	overlay: string?, -- "Ad" on a paid post, burned into the video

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
					local paid = spec.promo and spec.promo.paid == true
					local hashtags = { slugTag(spec.name), "#roblox" }
					if paid then
						table.insert(hashtags, 1, "#ad")
					end
					if not table.find(hashtags, rules.tag) then
						table.insert(hashtags, rules.tag)
					end
					local code = Attribution.code(platform, variant.id)
					local link = Attribution.link(spec, code)
					-- The search line stays: links in captions are not clickable everywhere.
					local lines = { hook, plan.search }
					if paid then
						table.insert(lines, 1, "#ad Paid partnership")
					end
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
						paidPartnership = paid,
						overlay = plan.ad, -- what the renderer burns in (Plan.ad)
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

-- Problems with a post's disclosure, empty when it may go out. `paid`: the spec's promo.paid.
function Export.compliance(post: Post, paid: boolean): { string }
	local out = {}
	if not post.aiGenerated then
		table.insert(out, `{post.file}: synthetic voice-over without the AI flag`)
	end
	if paid then
		if not post.paidPartnership then
			table.insert(out, `{post.file}: paid post without the paid-partnership flag`)
		end
		if post.overlay ~= "Ad" then
			table.insert(out, `{post.file}: paid post without the in-video Ad overlay`)
		end
		if post.hashtags[1] ~= "#ad" or not string.find(post.caption, "^#ad") then
			table.insert(out, `{post.file}: paid post without #ad up front`)
		end
	end
	return out
end

return Export
