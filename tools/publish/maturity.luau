--!strict
-- The Maturity & Compliance answers a game's audience tier implies (#206), for the owner to
-- confirm in Creator Hub. Roblox has no API to submit the questionnaire, and the factory never
-- tries: publishing only records the expected label and answers next to the run. Answers the
-- spec decides (violence, paid random items, paid trading) say where they came from.
local fs = require("@lune/fs")
local Audience = require("../factory/audience")

local Maturity = {}

local function yesNo(value: boolean): string
	return if value then "yes" else "no"
end

-- Templates whose core loop is combat; their violence is mild (the lowest label) on every tier.
Maturity.COMBAT = { fighter = true, defense = true, rpg = true }

-- Paid roll sources from the template's Rules.rollSources and the game's generated Config
-- (games/<slug>/Config.luau); none when the template has no roll sources.
function Maturity.paidRolls(spec: any): { string }
	local config = `games/{spec.slug}/Config.luau`
	local rules = `templates/{spec.template}/src/shared/Rules.luau`
	local names = {}
	if fs.isFile(config) and fs.isFile(rules) then
		local Rules = (require :: any)(`../../templates/{spec.template}/src/shared/Rules`)
		if Rules.rollSources then
			for _, source in Rules.rollSources(require(`../../games/{spec.slug}/Config`)) do
				if source.paid then
					table.insert(names, source.name)
				end
			end
		end
	end
	return names
end

local function violence(spec: any, cap: string): string
	if Maturity.COMBAT[spec.template] then
		return `Violence: mild ({spec.template} combat; the tier allows at most {cap})`
	end
	return `Violence: none (no combat in {spec.template}; the tier allows at most {cap})`
end

local function paidRandom(names: { string }): string
	if #names == 0 then
		return "Paid random items: none (no roll source is paid)"
	end
	local list = table.concat(names, ", ")
	return `Paid random items: yes ({list} cost Robux or a currency sold for Robux)`
end

-- The expected label and one line per questionnaire topic.
function Maturity.answers(spec: any): (string, { string })
	local tier = Audience.of(spec)
	assert(tier, `{spec.slug}: unknown audience {spec.audience}`)
	local trading = spec.social and spec.social.paidTrading
	return tier.label,
		{
			violence(spec, tier.violence),
			`Crude humour: at most {tier.crudeHumour}`,
			`Strong language: {yesNo(tier.strongLanguage)}`,
			`Romantic themes: {yesNo(tier.romance)}`,
			`Voice chat: {yesNo(tier.voiceChat)}`,
			"Blood, fear, gambling, alcohol: none unless the game adds it",
			paidRandom(Maturity.paidRolls(spec)),
			if trading
				then "Paid item trading: yes (social.paidTrading is on)"
				else "Paid item trading: no (social.paidTrading is off)",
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
