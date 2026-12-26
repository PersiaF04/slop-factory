--!strict
-- Rpg HUD strings and readouts, from the spec or this table (never literals in the client),
-- so they can be translated. Display only: the server owns every number shown.

local Rules = require("./Rules")

local Hud = {}

Hud.TEXT = {
	pick = "Choose your class",
	odds = "Gear drop odds",
	oddsButton = "Odds",
	stats = "Stats",
	shop = "Shop",
	leaveArena = "Leave %s", -- the door out of a dungeon arena
	close = "Close",
	party = "Party",
	leave = "Leave party",
	join = "Join",
	invite = "Invite",
	bag = "Bag",
	take = "Take",
	turnIn = "Turn in",
	away = "Welcome back! +%d rested XP: kills pay double",
	streak = "Daily XP streak",
	cell = "Day %d\n%d%%",
	claim = "Claim",
	pity = "Lucky drop %d/%d",
	session = "Session",
	index = "Index",
	indexSet = "%s %s (%d%%)", -- slot, count, completion
	indexItem = "%s (%s)", -- name or silhouette, rarity
	gains = { xp = "XP", levels = "levels", drops = "gear drops" },
	milestone = "%s (Lv %d)",
	levelMilestone = "Lv %d",
	reveal = "%s %s!", -- a drop's reveal card: rarity, then the gear's name
	rested = "Rested: +%d XP (kills pay double)",
	level = "Lv %d: %d/%d XP",
	takeGoal = "Take %s", -- the board is labelled in the world, so the rail line stays short
	run = "Run %s",
	unlock = "%s opens at Lv %d (Lv %d)",
	maxLevel = "Max Lv %d (Lv %d)",
	renown = "Renown %d: %d/%d XP",
	combo = "Combo x%d: +%d%% XP",
}

-- A quest board line and its button: take it, show progress, turn it in, or done.
function Hud.quest(quest: any, quests: any, level: number): (string, string?)
	local progress = quests.active[quest.id]
	if quests.done[quest.id] then
		return `{quest.name}: done`, nil
	elseif progress == nil then
		return `{quest.name} (Lv {quest.level}, {quest.xp} XP)`,
			if level >= quest.level then Hud.TEXT.take else nil
	elseif progress >= quest.count then
		return `{quest.name}: {progress}/{quest.count}`, Hud.TEXT.turnIn
	end
	return `{quest.name}: {progress}/{quest.count}`, nil
end

-- A goal from Rules.goals as one line; "" for none.
function Hud.goal(_config: any, goal: any?): string
	local text = Hud.TEXT
	if not goal then
		return ""
	elseif goal.kind == "level" then
		return string.format(text.level, goal.level, goal.have, goal.need)
	elseif goal.kind == "turnIn" then
		return `{text.turnIn}: {goal.name}`
	elseif goal.kind == "take" then
		return string.format(text.takeGoal, goal.name)
	elseif goal.kind == "run" then
		return string.format(text.run, goal.name)
	elseif goal.kind == "dungeon" then
		return string.format(text.unlock, goal.name, goal.need, goal.have)
	elseif goal.kind == "maxLevel" then
		return string.format(text.maxLevel, goal.need, goal.have)
	elseif goal.kind == "renown" then
		return string.format(text.renown, goal.rank, goal.have, goal.need)
	end
	return `{goal.name} {goal.have}/{goal.need}`
end

-- The goal rail queue (GoalRail.Goal list, soonest first): the next goal, the longer one,
-- then max level as the session goal when the longer one is a dungeon.
function Hud.rail(config: any, goals: any): { any }
	local list = { goals.next, goals.long }
	if goals.long and goals.long.kind == "dungeon" then
		list[3] = { kind = "maxLevel", have = goals.long.have, need = config.xp.maxLevel }
	end
	local queue = {}
	for i = 1, 3 do
		local goal = list[i]
		if goal then
			table.insert(queue, {
				id = `{goal.kind}:{goal.name or goal.need}`,
				text = Hud.goal(config, goal),
				progress = goal.have / math.max(1, goal.need),
			})
		end
	end
	return queue
end

-- Attention cues (framework Cues, passed in as `cues`; #295 part 19): a pulse on the attack
-- stat while points wait to be spent (the best next buy), a dot on Bag for gear not yet looked
-- at, a dot on the rail's first goal when a quest is ready to turn in, and the idle nudge on
-- the rail. Each clears when acted on. view: { class, points, newGear, goal }.
function Hud.cues(config: any, cues: any, state: any, view: any): { any }
	local list = {}
	for _, class in config.classes do
		if class.id == view.class and view.points > 0 then
			table.insert(list, cues.upgrade(if class.style == "magic" then "mana" else "strength"))
		end
	end
	if view.newGear > 0 then
		table.insert(list, cues.dot(`gear:{view.newGear}`, "bag"))
	end
	if view.goal and view.goal.kind == "turnIn" then
		table.insert(list, cues.dot(`turnIn:{view.goal.name}`, "goal"))
	end
	local nudge = cues.nudge(state, "goal")
	if nudge then
		table.insert(list, nudge)
	end
	return cues.visible(state, list)
end

-- XP gained between two HUD readouts (level, xp), across any level-ups in between.
function Hud.xpGain(config: any, level0: number, xp0: number, level: number, xp: number): number
	local gain = xp - xp0
	for l = level0, level - 1 do
		gain += Rules.xpToNext(config, l)
	end
	return math.max(0, gain)
end

-- A gear drop's feedback kind: "wow" for the rarest tier, else "reward". `before` and
-- `after` are bag contents (uid -> { id }); returns the new item's collectible, if any.
function Hud.drop(config: any, before: any, after: any): (any?, string)
	local rarest = config.gear.rarities[#config.gear.rarities].name
	for uid, item in after do
		if before[uid] == nil then
			for _, gear in config.gear.collectibles do
				if gear.id == item.id then
					return gear, if gear.rarity == rarest then "wow" else "reward"
				end
			end
		end
	end
	return nil, "reward"
end

-- A bag entry; "* " marks equipped gear.
function Hud.gear(item: any, equipped: boolean): string
	return `{if equipped then "* " else ""}{item.name} ({item.rarity}, {item.slot})`
end

function Hud.status(level: number, xp: number, toNext: number, mana: number): string
	return `Lv {level}  XP {xp}/{toNext}  Mana {math.floor(mana)}`
end

-- The session summary's milestone (SessionHooks.Milestone): levels to the longer goal.
function Hud.milestone(goals: any): any?
	local long = goals.long
	if not long then
		return nil
	end
	local name = if long.name
		then string.format(Hud.TEXT.milestone, long.name, long.need)
		else string.format(Hud.TEXT.levelMilestone, long.need)
	return { name = name, progress = long.have, needed = long.need }
end

-- The gear index's sets (StatusScreens.Set_): one per slot, in the spec's gear order.
function Hud.indexSets(config: any): { any }
	local sets, bySlot = {}, {}
	for _, gear in config.gear.collectibles do
		local set = bySlot[gear.slot]
		if not set then
			set = {
				name = string.upper(string.sub(gear.slot, 1, 1)) .. string.sub(gear.slot, 2),
				items = {},
			}
			bySlot[gear.slot] = set
			table.insert(sets, set)
		end
		table.insert(set.items, { id = gear.id, name = gear.name, rarity = gear.rarity })
	end
	return sets
end

-- Gear ids in the bag, for StatusScreens.index's `owned`.
function Hud.owned(bag: any): { [string]: boolean }
	local owned = {}
	for _, item in bag do
		owned[item.id] = true
	end
	return owned
end

-- The join panel's title: the rested XP banked while away, else the streak calendar's.
function Hud.welcome(banked: number): string
	return if banked > 0 then string.format(Hud.TEXT.away, banked) else Hud.TEXT.streak
end

-- A streak calendar cell (SessionHooks.Cell): its day and reward (percent of a level).
function Hud.cell(cell: any): string
	return string.format(Hud.TEXT.cell, cell.streak, cell.reward)
end

-- The rested pool under the status line; "" once spent.
function Hud.rested(pool: number): string
	return if pool > 0 then string.format(Hud.TEXT.rested, pool) else ""
end

-- A stat button: "+ Strength (7)" while points remain, else just the value.
function Hud.stat(name: string, value: number, points: number): string
	local title = string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
	return if points > 0 then `+ {title} ({value})` else `{title} {value}`
end

function Hud.points(points: number): string
	return `Stat points: {points}`
end

-- The class's ability on its action button.
function Hud.ability(config: any, class: string): any
	for _, ability in config.abilities do
		if ability.class == class then
			return ability
		end
	end
	return nil
end

return Hud
