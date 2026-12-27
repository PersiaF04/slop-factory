--!strict
-- QuestLine (#1144): the always-visible quest line's progress count beside its goal, so
-- "Unlock Cloud Isle" reads "3.2K/5K" too. Pure, for a Lune spec; client/ui/QuestLine draws it.
-- A goal from Rules.goals carries `have`/`need`; the index goal leaves them out because its
-- text already counts. Display only: the server decides every unlock and purchase.
local QuestLine = {}

-- "have/need" in `text.count` (Rules.GOAL_TEXT) with both abbreviated, `have` held between 0
-- and `need`; nil when the goal carries no amounts or needs nothing. Abbreviating rounds down,
-- so a near-miss (1,120 of 1,150) would read "1.1K/1.1K": it reads what is left ("30 to go").
function QuestLine.count(goal: any?, text: any, abbreviate: (number) -> string): string?
	local have, need = goal and goal.have, goal and goal.need
	if type(have) ~= "number" or type(need) ~= "number" or need <= 0 then
		return nil
	end
	have = math.clamp(math.floor(have), 0, need)
	local shown, total = abbreviate(have), abbreviate(need)
	if have < need and shown == total then
		return string.format(text.short, abbreviate(math.ceil(need - have)))
	end
	return string.format(text.count, shown, total)
end

-- A goal in reach right now: the line wears its ready look until it is spent.
function QuestLine.ready(goal: any?): boolean
	return goal ~= nil and (goal.progress or 0) >= 1
end

return table.freeze(QuestLine)
