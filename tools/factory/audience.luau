--!strict
-- Audience tiers (#206). A spec may set `audience`; it defaults to all-ages. Each tier maps to
-- the Roblox content maturity label its content must stay within (docs/decisions.md) and
-- says what that content may hold, so the content lint and the publish step read one table.
-- Text filtering applies on every tier; no tier allows hateful or sexual content, or content
-- aimed at real people.

local Audience = {}

export type Tier = {
	id: string,
	label: string, -- Roblox content maturity label
	minAge: number, -- the youngest player Roblox shows that label to
	humour: { string },
	violence: "mild" | "moderate" | "strong",
	crudeHumour: "mild" | "moderate",
	strongLanguage: boolean,
	romance: boolean,
	voiceChat: boolean, -- whether the game may turn on Roblox voice chat
}

-- Ordered from widest reach to narrowest; a higher index allows more.
Audience.TIERS = {
	{
		id = "all-ages",
		label = "Mild",
		minAge = 5,
		humour = { "slapstick", "absurd", "irony", "meta", "deadpan" },
		violence = "mild",
		crudeHumour = "mild",
		strongLanguage = false,
		romance = false,
		voiceChat = false,
	},
	{
		id = "teen",
		label = "Moderate",
		minAge = 9,
		humour = { "slapstick", "absurd", "irony", "meta", "deadpan", "roast" },
		violence = "moderate",
		crudeHumour = "moderate",
		strongLanguage = false,
		romance = false,
		voiceChat = false,
	},
	{
		id = "mature",
		label = "Restricted",
		minAge = 18, -- ID-verified players only
		humour = { "slapstick", "absurd", "irony", "meta", "deadpan", "roast", "dark" },
		violence = "strong",
		crudeHumour = "moderate",
		strongLanguage = true,
		romance = true,
		voiceChat = true,
	},
} :: { Tier }

Audience.DEFAULT = "all-ages"

-- The spec's tier (the default when unset), or nil for an unknown id.
function Audience.of(spec: any): Tier?
	local id = spec.audience or Audience.DEFAULT
	for _, tier in Audience.TIERS do
		if tier.id == id then
			return tier
		end
	end
	return nil
end

-- Whether content rated for tier `needed` may appear in a game of tier `game`.
function Audience.allows(game: string, needed: string): boolean
	local rank = {}
	for index, tier in Audience.TIERS do
		rank[tier.id] = index
	end
	return rank[game] ~= nil and rank[needed] ~= nil and rank[needed] <= rank[game]
end

return Audience
