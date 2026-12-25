-- The engagement report's machine-loadable rules (docs/research/2026-12-engagement.md, Part 3),
-- read straight from the report's `engagement_rules` YAML block so there is one copy to update.
-- `check` says who enforces a rule: `sim` (tools/sim), `telemetry` (live analytics) or `lint`;
-- `tier` is E (evidence), P (platform/legal) or H (hypothesis: report it, A/B test it).
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Engagement = {}

Engagement.PATH = "docs/research/2026-12-engagement.md"

-- The decoded `engagement_rules` table from a report's text.
function Engagement.parse(text: string): any
	local block = string.match(text, "```yaml\n(engagement_rules:.-)\n```")
	assert(block, "no engagement_rules YAML block in the report")
	local decoded = serde.decode("yaml", block).engagement_rules
	assert(type(decoded.rules) == "table" and #decoded.rules > 0, "engagement_rules has no rules")
	return decoded
end

function Engagement.load(path: string?): any
	return Engagement.parse(fs.readFile(path or Engagement.PATH))
end

-- The rule with this id, or nil.
function Engagement.rule(rules: any, id: string): any
	for _, rule in rules.rules do
		if rule.id == id then
			return rule
		end
	end
	return nil
end

-- Rules checked by `check` that apply to a genre key (the report's keys: tower_defence and
-- anime_fighter are the defense and fighter templates).
Engagement.GENRES = { defense = "tower_defence", fighter = "anime_fighter" }

function Engagement.forGenre(rules: any, template: string, check: string): { any }
	local genre = Engagement.GENRES[template] or template
	local out = {}
	for _, rule in rules.rules do
		if rule.check == check and table.find(rule.applies_to, genre) then
			table.insert(out, rule)
		end
	end
	return out
end

return Engagement
