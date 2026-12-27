--!strict
-- The Goals board (#1178): the goal queue (Rules.goals) as a stack of paper task cards. Pure:
-- which cards show and in what order (ready first, then open, then this session's stamped
-- ones) and which goals the session finished.
-- Display only: the server still decides every buy, hatch, unlock and rebirth.
local GoalBoard = {}

GoalBoard.MAX_DONE = 3 -- stamped cards kept from this session, newest first

export type Goal = { id: string, text: string, progress: number }
export type State = "ready" | "open" | "done"
export type Card = { id: string, kind: string, text: string, fill: number, state: State }
export type Board = { last: { [string]: Goal }, done: { Card } }

-- The goal kinds, each with the panel its Go button opens (the index's never fills to ready).
GoalBoard.KINDS = table.freeze({ "upgrade", "egg", "zone", "rebirth", "index" })
GoalBoard.OPENS =
	table.freeze({ upgrade = "shop", egg = "shop", zone = "shop", rebirth = "rebirth" })

function GoalBoard.new(): Board
	return { last = {}, done = {} }
end

-- "upgrade:3" -> "upgrade"; an id with no known kind reads as the index.
function GoalBoard.kind(id: string): string
	local kind = string.match(id, "^(%a+)")
	return if kind and table.find(GoalBoard.KINDS, kind) then kind else "index"
end

-- Note the live queue. A goal that leaves it after reaching 100% was finished this session and
-- is stamped; a repeat (the next egg) moves its stamp to the top instead of stacking. A counted
-- goal that steps back (a critter released: egg:4 -> egg:3) was not finished, so no stamp.
local function step(id: string): number
	return tonumber(string.match(id, ":(%d+)$")) or math.huge
end
function GoalBoard.track(board: Board, queue: { Goal })
	local live, at = {}, {}
	for _, goal in queue do
		live[goal.id], at[GoalBoard.kind(goal.id)] = true, step(goal.id)
	end
	for id, goal in board.last do
		local back = (at[GoalBoard.kind(id)] or math.huge) < step(id)
		if not live[id] and goal.progress >= 1 and not back then
			for i, card in board.done do
				if card.text == goal.text then
					table.remove(board.done, i)
					break
				end
			end
			local card: Card =
				{ id = id, kind = GoalBoard.kind(id), text = goal.text, fill = 1, state = "done" }
			table.insert(board.done, 1, card)
			board.done[GoalBoard.MAX_DONE + 1] = nil
		end
	end
	board.last = {}
	for _, goal in queue do
		board.last[goal.id] = { id = goal.id, text = goal.text, progress = goal.progress }
	end
end

-- The cards top to bottom: ready to act on, then the rest of the queue in order, then stamps.
function GoalBoard.cards(board: Board, queue: { Goal }): { Card }
	local ready: { Card }, open: { Card } = {}, {}
	for _, goal in queue do
		local fill = math.clamp(goal.progress, 0, 1)
		local state: State = if fill >= 1 then "ready" else "open"
		local card: Card = {
			id = goal.id,
			kind = GoalBoard.kind(goal.id),
			text = goal.text,
			fill = fill,
			state = state,
		}
		table.insert(if state == "ready" then ready else open, card)
	end
	for _, card in open do
		table.insert(ready, card)
	end
	for _, card in board.done do
		table.insert(ready, card)
	end
	return ready
end

return GoalBoard
