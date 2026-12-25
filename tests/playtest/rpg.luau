--!strict
-- Scripted new player for the rpg playtest (#295 part 15), through the real Rules: picks the
-- first class, then fights the zone's enemies in turn with its ability (one hit a cooldown,
-- a few seconds' walk between kills), takes and turns in each quest the HUD points at and
-- spends its stat points on the attack stat. Like a new player it swings once on the walk to its
-- first enemy, so that swing whiffs (Rules.whiffs, the funny fail). Its goals are the HUD's (Rules.goals), timed at
-- its own kill rate. Gear drops are left out: their chance only adds rewards.
local Bot = {}
Bot.TICK = 0.5
Bot.WALK = 3 -- seconds between kills: finding and reaching the next enemy
Bot.ERRAND = 20 -- seconds per pickup or delivery (the server counts a pickup once per 20 s)

function Bot.deps(_f: any, t: any): any
	return { rules = t.Rules }
end

function Bot.new(config: any, deps: any)
	local Rules = deps.rules
	local data = Rules.defaults()
	local class = config.classes[1]
	local ability
	for _, entry in config.abilities do
		ability = ability or (if entry.class == class.id then entry else nil)
	end
	local zone = config.zones[1]
	local kills, hp, busy, walkedIn = 0, 0, 0, false
	local self = { data = data }

	local function enemy(): any
		local id = zone.enemies[kills % #zone.enemies + 1]
		for _, e in config.enemies do
			if e.id == id then
				return e
			end
		end
		return nil
	end
	local function damage(): number
		return ability.power * Rules.derived(config, data).power
	end
	-- Seconds per kill and XP per second at the bot's rate, over the zone's enemy mix.
	local function rates(): (number, number)
		local seconds, xp = 0, 0
		for _, id in zone.enemies do
			for _, e in config.enemies do
				if e.id == id then
					seconds += math.ceil(e.health / damage()) * ability.cooldown + Bot.WALK
					xp += e.xp
				end
			end
		end
		return seconds / #zone.enemies, xp / seconds
	end

	function self.step(_, now: number): { string }
		local events, level = {}, data.level
		if data.class == "" then
			Rules.pickClass(config, data, class.id)
			return events
		end
		for _, goal in { Rules.goals(config, data).next } do
			if goal.kind == "take" or goal.kind == "turnIn" then
				for _, quest in config.quests do
					if quest.name == goal.name and goal.kind == "take" then
						data.quests.active[quest.id] = 0
					elseif quest.name == goal.name then
						data.quests.active[quest.id] = nil -- Quests.turnIn: a bounty is never done
						data.quests.done[quest.id] = if quest.repeatable then nil else true
						Rules.addXp(config, data, quest.xp)
						table.insert(events, "reward")
					end
				end
			end
		end
		for id, progress in data.quests.active do -- pickups and deliveries on the way
			for _, quest in config.quests do
				if quest.id == id and quest.kind ~= "kill" and now % Bot.ERRAND < Bot.TICK then
					data.quests.active[id] = math.min(quest.count, progress + 1)
				end
			end
		end
		if now < busy then
			return events
		end
		if not walkedIn then
			walkedIn, busy = true, now + Bot.WALK
			table.insert(events, "funny") -- no enemy in reach yet: the first swing whiffs
			return events
		end
		local target = enemy()
		hp = if hp <= 0 then target.health else hp
		hp -= damage()
		busy = now + ability.cooldown
		if hp <= 0 then
			kills += 1
			busy += Bot.WALK
			Rules.addXp(config, data, target.xp)
			for id, progress in data.quests.active do
				for _, quest in config.quests do
					if quest.id == id and quest.kind == "kill" and quest.target == target.id then
						data.quests.active[id] = math.min(quest.count, progress + 1)
					end
				end
			end
			table.insert(events, "reward")
		end
		if data.level > level then
			Rules.spend(data, if class.style == "magic" then "mana" else "strength", data.points)
			table.insert(events, "purchase") -- stat points spent: the rpg's upgrade
			table.insert(events, "wow")
		end
		return events
	end

	-- Seconds to the HUD's next goal at the bot's own kill rate, and the HUD's longer goal.
	function self.goals(_): { next: number?, long: string? }
		if data.class == "" then
			return { next = Bot.TICK, long = "class" } -- the picker is the goal on screen
		end
		local goals = Rules.goals(config, data)
		local goal = goals.next
		local perKill, xpRate = rates()
		local seconds = Bot.WALK * 3 -- a walk to the board or a run's entrance
		if goal.kind == "level" then
			seconds = (goal.need - goal.have) / xpRate
		elseif goal.kind == "quest" then
			local kind
			for _, quest in config.quests do
				kind = if quest.name == goal.name then quest.kind else kind
			end
			local each = if kind == "kill" then perKill * #zone.enemies else Bot.ERRAND
			seconds = (goal.need - goal.have) * each
		end
		return { next = seconds, long = goals.long and goals.long.kind }
	end

	return self
end

return Bot
