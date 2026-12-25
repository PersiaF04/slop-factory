--!strict
-- The Maturity & Compliance answers a game's audience tier implies (#206), for the owner to
-- confirm in Creator Hub. Roblox has no API to submit the questionnaire, and the factory never
-- tries: publishing only records the expected label and answers next to the run.
local Audience = require("../factory/audience")

local Maturity = {}

local function yesNo(value: boolean): string
	return if value then "yes" else "no"
end

-- The expected label and one line per questionnaire topic.
function Maturity.answers(spec: any): (string, { string })
	local tier = Audience.of(spec)
	assert(tier, `{spec.slug}: unknown audience {spec.audience}`)
	return tier.label,
		{
			`Violence: at most {tier.violence}`,
			`Crude humour: at most {tier.crudeHumour}`,
			`Strong language: {yesNo(tier.strongLanguage)}`,
			`Romantic themes: {yesNo(tier.romance)}`,
			`Voice chat: {yesNo(tier.voiceChat)}`,
			"Blood, fear, gambling, alcohol: none unless the game adds it",
			"Paid random items: disclose if the spec sells any",
		}
end

-- Markdown for the CI job summary: the label to expect and the answers to confirm.
function Maturity.summary(spec: any): string
	local label, lines = Maturity.answers(spec)
	local tier = spec.audience or Audience.DEFAULT
	local out = {
		`### {spec.name}: expect the **{label}** maturity label ({tier})`,
		"Confirm in Creator Hub (Maturity & Compliance questionnaire); never auto-submitted.",
		"",
	}
	for _, line in lines do
		table.insert(out, `- {line}`)
	end
	return table.concat(out, "\n") .. "\n"
end

return Maturity
