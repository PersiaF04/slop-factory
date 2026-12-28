--!strict
-- Tutorials (#1611, Persia 12-28: "lock first time players into a tutorial for all minigames").
-- data.tutorials[minigameId] = true once its guided first run is done (save v6). Entering a
-- MinigameList minigame without it makes that the active tutorial; the minigame runs it and
-- calls finish. TutorialSync sends the client { done = { [id] = true }, active = id? }.
local MinigameList = require("./MinigameList")

local Tutorials = {}

local IDS = {}
for _, row in MinigameList.TEXT.rows do
	IDS[row[1]] = true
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

-- The server API. save: the live save or nil; push: TutorialSync:FireClient.
function Tutorials.new(deps: { save: (any) -> any?, push: (any, any) -> () })
	local active: { [any]: string } = {}
	local self = {}
	function self.publish(player: any)
		local data = deps.save(player)
		local done = table.clone(data and data.tutorials or {})
		deps.push(player, { done = done, active = active[player] })
	end

	function self.done(player: any, id: string): boolean
		return Tutorials.done(deps.save(player), id)
	end

	-- A player entered minigame `id` (its pad or GoMinigame): true when it's their tutorial.
	function self.enter(player: any, id: string): boolean
		local data = deps.save(player)
		if not data or not Tutorials.known(id) or Tutorials.done(data, id) then
			return false
		end
		active[player] = id
		self.publish(player)
		return true
	end

	function self.active(player: any, id: string): boolean
		return active[player] == id
	end

	-- Finished: saved once, the active flag cleared, the client told. Repeats change nothing.
	function self.finish(player: any, id: string): boolean
		local data = deps.save(player)
		if not data or not Tutorials.finish(data, id) then
			return false
		end
		active[player] = if active[player] == id then nil else active[player]
		self.publish(player)
		return true
	end

	function self.leave(player: any)
		active[player] = nil
	end
	return self
end

return table.freeze(Tutorials)
