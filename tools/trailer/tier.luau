--!strict
-- How promo follows the game's audience tier (#206): the stock hook lines clips open on, the
-- audience the laugh judge scores for, a caption line on adult clips, and the per-platform
-- audience setting written into each export manifest. Paid ad targeting stays the owner's
-- call: nothing here targets or buys anything. Mature clips are never aimed at minors.
local Audience = require("../factory/audience")

export type Promo = {
	hooks: { reveal: string, powerUp: string, challenge: string },
	judge: string, -- who the laugh judge scores `funny` for
	unsafe: string, -- what makes the judge set `kidSafe` false (above the tier)
	caption: string?, -- appended to every caption
	adultsOnly: boolean,
}

local Tier = {}

Tier.PROMO = {
	["all-ages"] = {
		hooks = {
			reveal = "Wait for it...",
			powerUp = "Watch this power-up",
			challenge = "Can you do this?",
		},
		judge = "9-14 year olds, with irony and deadpan that land for their older siblings",
		unsafe = "mean, adult, scary for kids",
		adultsOnly = false,
	},
	teen = {
		hooks = {
			reveal = "Wait for it...",
			powerUp = "Rate this glow-up",
			challenge = "Bet you can't do this",
		},
		judge = "13-17 year olds who like roasts and sharp irony",
		unsafe = "cruel, adult, gory",
		adultsOnly = false,
	},
	mature = {
		hooks = {
			reveal = "Wait. For. It.",
			powerUp = "Peak power-up energy",
			challenge = "Nobody does this first try",
		},
		judge = "adults 18 and over",
		unsafe = "hateful, sexual, aimed at minors",
		caption = "18+ | ID-verified players only",
		adultsOnly = true,
	},
} :: { [string]: Promo }

-- What the owner sets on each platform before posting; adults-only clips are restricted to 18+.
Tier.PLATFORM = {
	tiktok = { everyone = "audience: everyone", adults = "audience controls: 18 and older" },
	reels = { everyone = "audience: everyone", adults = "minimum age: 18" },
	shorts = { everyone = "made for kids: no", adults = "made for kids: no; age restriction: 18+" },
}

-- The spec's tier (default all-ages) with its promo rules.
function Tier.of(spec: any): (Audience.Tier, Promo)
	local tier = assert(Audience.of(spec), `unknown audience {spec.audience}`)
	return tier, Tier.PROMO[tier.id]
end

-- The `audience` block of one export manifest post.
function Tier.settings(spec: any, platform: string): any
	local tier, promo = Tier.of(spec)
	local setting = Tier.PLATFORM[platform]
	return {
		tier = tier.id,
		minAge = tier.minAge,
		adultsOnly = promo.adultsOnly,
		madeForKids = false,
		setting = if promo.adultsOnly then setting.adults else setting.everyone,
	}
end

return Tier
