--!strict
-- Scripted new player for the collector playtest (#295 part 9), through the real Rules: the
-- belt rolls a character every belt.every seconds with the harness's deterministic draw, placed
-- characters pay Rules.income every second, and onboarding's guarantee pays for the cheapest
-- priced one. The bot buys the cheapest offer it can afford that beats its weakest placed
-- character (any, while a slot is free) and places it over the weakest. A buy is a reward; a
-- Rare or rarer one a wow (View.fx). With nothing to buy it taps a Rare-or-rarer offer it can't
-- afford, which blows a raspberry (Rules.fumbles, the funny fail). Goals are the HUD's.
local Bot = {}
Bot.TICK = 1

function Bot.deps(f: any, t: any): any
	local seed = 295 -- the harness's LCG: the same in Lune and the engine place
	local collection = f.Collectibles.new(t.Config.collection)
	return {
		rules = t.Rules,
		collection = collection,
		economy = f.Economy.new(t.Config.currencies),
		inventory = f.Inventory.new({
			collection = collection,
			capacity = t.Config.base.storage,
			slots = t.Config.base.slots,
		}),
		draw = function()
			return f.Collectibles.roll(collection, function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end)
		end,
	}
end

function Bot.new(config: any, deps: any)
	local Rules, collection, economy, inventory =
		deps.rules, deps.collection, deps.economy, deps.inventory
	local data = Rules.defaults(config)
	local belt = { offers = {}, next = 0 }
	local self = { data = data, belt = belt }
	local lastFumble: number? = nil
	local function never(_passId: number): boolean
		return false
	end

	local function income(): number
		return Rules.income(collection, data, {}, Rules.bonus(config, data, never, 0))
	end

	-- The weakest placed character's uid and income (-1 while a slot is free).
	local function weakest(): (string?, number)
		local uid, low, placed = nil, math.huge, 0
		for id, item in data.inventory do
			if item.equipped then
				placed += 1
				if collection.byId[item.id].income < low then
					uid, low = id, collection.byId[item.id].income
				end
			end
		end
		return uid, if placed < config.base.slots then -1 else low
	end

	function self.step(_, now: number): { string }
		if now == Bot.TICK then -- onboarding's guarantee: the cheapest priced character's price
			local cheapest = math.huge
			for _, item in config.collection.collectibles do
				cheapest = if item.value > 0 then math.min(cheapest, item.value) else cheapest
			end
			economy:apply(
				"bot",
				data,
				{ currency = config.cash, amount = cheapest, reason = "Gameplay" }
			)
		end
		if now % config.belt.every == 0 then
			Rules.addOffer(config, belt, deps.draw().id, now)
		end
		economy:apply(
			"bot",
			data,
			{ currency = config.cash, amount = income(), reason = "Gameplay" }
		)
		local cash, low, pick = economy:balance(data, config.cash), select(2, weakest()), nil
		for uid, offer in belt.offers do
			local character = collection.byId[offer.id]
			if offer.expires > now and character.value <= cash and character.income > low then
				pick = if pick
						and collection.byId[belt.offers[pick].id].value <= character.value
					then pick
					else uid
			end
		end
		if not pick then -- an eager new player taps the shiny one rolling past anyway
			for uid, offer in belt.offers do
				local character = collection.byId[offer.id]
				local shiny = character.rarity ~= "Common" and character.value > cash
				pick = if offer.expires > now and shiny then uid else pick
			end
		end
		local id = pick and belt.offers[pick].id
		local bought, why = nil, nil
		if pick then
			bought, why = Rules.buy(config, economy, inventory, "bot", data, belt, pick, now)
		end
		if not bought then
			local funny = Rules.fumbles(why, lastFumble, now)
			lastFumble = if funny then now else lastFumble
			return if funny then { "funny" } else {}
		end
		local old = weakest()
		if low >= 0 and old then
			inventory:setEquipped(data, old, false)
		end
		inventory:setEquipped(data, bought, true)
		Rules.discover(data)
		return { if collection.byId[id].rarity == "Common" then "reward" else "wow", "purchase" }
	end

	function self.goals(_): { next: number?, long: string? }
		local goals = Rules.goals(config, collection, data, income(), config.base.slots)
		local goal = goals.next or goals.rebirth
		return { next = goal.seconds, long = `Rebirth {goals.rebirth.cost}` }
	end

	return self
end

return Bot
