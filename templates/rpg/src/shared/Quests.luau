--!strict
-- Rpg quests from NPC boards: accept, progress on kills, pickups and deliveries, turn in
-- once for XP. data.quests = { active = { [id] = progress }, done = { [id] = true } }.

local Quests = {}

local function find(config: any, id: any): any
	for _, quest in config.quests do
		if quest.id == id then
			return quest
		end
	end
	return nil
end

-- Takes a quest from a board: known, not active or done, and the level is high enough.
-- A `repeatable` quest (a bounty) is never done: it can be taken again once turned in.
function Quests.accept(config: any, data: any, id: any): (boolean, string?)
	local quest, quests = find(config, id), data.quests
	if quest == nil then
		return false, "unknown"
	end
	if quests.active[id] ~= nil or quests.done[id] then
		return false, "taken"
	end
	if data.level < quest.level then
		return false, "level"
	end
	quests.active[id] = 0
	return true, nil
end

-- Server events: ("kill", enemyId), ("collect", pickupId) or ("deliver", npcId). Moves
-- every matching active quest on, never past its count.
function Quests.progress(config: any, data: any, kind: string, target: string)
	for id, progress in data.quests.active do
		local quest = find(config, id)
		if quest and quest.kind == kind and quest.target == target then
			data.quests.active[id] = math.min(quest.count, progress + 1)
		end
	end
end

-- Turns in a finished quest; returns its xp exactly once (0 when not finished).
function Quests.turnIn(config: any, data: any, id: any): number
	local quest = find(config, id)
	local progress = data.quests.active[id]
	if quest == nil or progress == nil or progress < quest.count then
		return 0
	end
	data.quests.active[id] = nil
	data.quests.done[id] = if quest.repeatable then nil else true
	return quest.xp
end

return Quests
