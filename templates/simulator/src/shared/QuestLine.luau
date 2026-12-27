--!strict
-- QuestLine (#1144): the always-visible quest line's progress count beside its goal, so
-- "Unlock Cloud Isle" reads "3.2K/5K" too. Pure, for a Lune spec; client/ui/QuestLine draws it.
-- A goal from Rules.goals carries `have`/`need`; the index goal leaves them out because its
-- text already counts. Display only: the server decides every unlock and purchase.
local QuestLine = {}

-- "have/need" in `format` (Rules.GOAL_TEXT.count) with both abbreviated, `have` held between
-- 0 and `need`; nil when the goal carries no amounts or needs nothing.
function QuestLine.count(goal: any?, format: string, abbreviate: (number) -> string): string?
	local have, need = goal and goal.have, goal and goal.need
	if type(have) ~= "number" or type(need) ~= "number" or need <= 0 then
		return nil
	end
	return string.format(
		format,
		abbreviate(math.clamp(math.floor(have), 0, need)),
		abbreviate(need)
	)
end

-- A goal in reach right now: the line wears its ready look until it is spent.
function QuestLine.ready(goal: any?): boolean
	return goal ~= nil and (goal.progress or 0) >= 1
end

return table.freeze(QuestLine)
