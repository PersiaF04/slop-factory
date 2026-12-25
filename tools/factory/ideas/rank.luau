--!strict
-- `factory ideas`, step 1: which templates to draft next. A template scores its trend
-- `rising` (0..1, from the owner's research notes) plus KEEP for each of its games the nightly
-- kill/keep job marked keep, minus KILL for each it marked kill. Only templates with a hook
-- (a unique mechanic idea from the notes) are drafted; ties break by template name.
local Rank = {}

Rank.KEEP = 0.25
Rank.KILL = 0.25

export type Hook = { template: string, mechanic: string }
export type Pick = { template: string, score: number, hooks: { Hook } }

-- trends: { formats: { { template, rising } }, hooks: { Hook } }
-- report: the kill/keep job's report ({ games = { { slug, verdict } } }), or nil before it ran.
-- templates: slug -> template for every game in games/.
function Rank.pick(trends: any, report: any?, templates: { [string]: string }): { Pick }
	local scores: { [string]: number } = {}
	for _, format in trends.formats or {} do
		scores[format.template] = (scores[format.template] or 0) + format.rising
	end
	for _, game in (report and report.games) or {} do
		local template = templates[game.slug]
		if template and scores[template] then
			local delta = if game.verdict == "keep"
				then Rank.KEEP
				elseif game.verdict == "kill" then -Rank.KILL
				else 0
			scores[template] += delta
		end
	end
	local picks: { Pick } = {}
	for template, score in scores do
		local hooks = {}
		for _, hook in trends.hooks or {} do
			if hook.template == template then
				table.insert(hooks, hook)
			end
		end
		if #hooks > 0 then
			table.insert(picks, { template = template, score = score, hooks = hooks })
		end
	end
	table.sort(picks, function(a, b)
		return if a.score == b.score then a.template < b.template else a.score > b.score
	end)
	return picks
end

return Rank
