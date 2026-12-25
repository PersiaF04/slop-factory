--!strict
-- Rpg HUD strings and readouts, from the spec or this table (never literals in the client),
-- so they can be translated. Display only: the server owns every number shown.

local Hud = {}

Hud.TEXT = {
	pick = "Choose your class",
	odds = "Gear drop odds",
	close = "Close",
	party = "Party",
	leave = "Leave party",
	join = "Join",
	invite = "Invite",
	bag = "Bag",
	take = "Take",
	turnIn = "Turn in",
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

-- A bag entry; "* " marks equipped gear.
function Hud.gear(item: any, equipped: boolean): string
	return `{if equipped then "* " else ""}{item.name} ({item.rarity}, {item.slot})`
end

function Hud.status(level: number, xp: number, toNext: number, mana: number): string
	return `Lv {level}  XP {xp}/{toNext}  Mana {math.floor(mana)}`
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
