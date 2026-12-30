--!strict
-- Tutorials (#1611, Persia 12-28: "lock first time players into a tutorial for all minigames").
-- data.tutorials[minigameId] = true once its guided first run is done (save v6). Entering a
-- MinigameList minigame without it makes that the active tutorial; the minigame runs it and
-- calls finish. TutorialSync sends the client { done = { [id] = true }, active = id?, step? }.
-- A scripted run (shared/TutorialScript, #1756 C4) walks its steps on the minigame's events
-- through advance; `step` = { id, text, aim, index, of } is the line the overlay shows. The
-- step lives only for this session: leaving keeps the run locked and it restarts next entry.
local MinigameList = require("./MinigameList")
local TutorialScript = require("./TutorialScript")

local Tutorials = {}

local IDS, INDEX = {}, {} -- INDEX[id] is the game's MinigameList row: the funnel event's value
for index, row in MinigameList.TEXT.rows do
	IDS[row[1]], INDEX[row[1]] = true, index
end
function Tutorials.known(id: any): boolean
	return IDS[id] == true
end

function Tutorials.done(data: any, id: string): boolean
	return data ~= nil and type(data.tutorials) == "table" and data.tutorials[id] == true
end

-- Marks `id` finished; true only the first time.
function Tutorials.finish(data: any, id: string): boolean
	if not Tutorials.known(id) or Tutorials.done(data, id) then
		return false
	end
	data.tutorials = if type(data.tutorials) == "table" then data.tutorials else {}
	data.tutorials[id] = true
	return true
end

-- The server API. save: the live save or nil; push: TutorialSync:FireClient; tutor (optional):
-- the tutorial funnel's hook (#1756), called (player, data, id, kind, rowIndex) at a guided
-- run's start, finish and skip (leaving mid-tutorial) — wired to server/Funnel by init.server.
function Tutorials.new(deps: {
	save: (any) -> any?,
	push: (any, any) -> (),
	tutor: ((any, any, string, string, number) -> ())?,
})
	local active: { [any]: string } = {}
	local at: { [any]: number } = {} -- the scripted step index of the active run
	local self = {}
	local function step(player: any): any?
		local id = active[player]
		local steps = id and TutorialScript.steps(id)
		if not steps then
			return nil
		end
		local list = steps :: { TutorialScript.Step }
		local index = at[player] or 1
		local s = list[index]
		return s
			and { id = s.id, text = s.text, aim = s.aim, input = s.input, index = index, of = #list }
	end
	function self.publish(player: any)
		local data = deps.save(player)
		local done = table.clone(data and data.tutorials or {})
		deps.push(player, { done = done, active = active[player], step = step(player) })
	end
	function self.done(player: any, id: string): boolean
		return Tutorials.done(deps.save(player), id)
	end
	local function tutor(player: any, data: any, id: string, kind: string)
		if deps.tutor then
			deps.tutor(player, data, id, kind, INDEX[id] or 0)
		end
	end

	-- A player entered minigame `id` (its pad or GoMinigame): true when it's their tutorial.
	function self.enter(player: any, id: string): boolean
		local data = deps.save(player)
		if not data or not Tutorials.known(id) or Tutorials.done(data, id) then
			return false
		end
		active[player], at[player] = id, 1
		tutor(player, data, id, "start")
		self.publish(player)
		return true
	end

	-- The minigame reports `event` for `player`: it moves a scripted run on a step, and the
	-- last step's event finishes the tutorial. True when it moved.
	function self.advance(player: any, id: string, event: string): boolean
		if active[player] ~= id then
			return false
		end
		local index, finished = TutorialScript.advance(id, at[player] or 1, event)
		if index == (at[player] or 1) then
			return false
		end
		at[player] = index
		if finished then
			return self.finish(player, id)
		end
		self.publish(player)
		return true
	end

	function self.active(player: any, id: string): boolean
		return active[player] == id
	end
	function self.leave(player: any)
		local id = active[player] -- leaving mid-tutorial is the run's skip leg
		active[player], at[player] = nil, nil
		local data = id and deps.save(player)
		if id and data then
			tutor(player, data, id, "skip")
		end
		self.publish(player)
	end

	-- Finished: saved once, the active flag cleared, the client told. Repeats change nothing.
	function self.finish(player: any, id: string): boolean
		local data = deps.save(player)
		if not data or not Tutorials.finish(data, id) then
			return false
		end
		tutor(player, data, id, "finish")
		if active[player] == id then
			active[player], at[player] = nil, nil
		end
		self.publish(player)
		return true
	end

	return self
end

return table.freeze(Tutorials)
