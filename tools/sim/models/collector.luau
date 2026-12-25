-- Collector genre model for the economy simulator: buy off the belt any character that beats the
-- weakest placed one (any, while a slot is free), placing it over the weakest, then rebirth once
-- nothing on the belt beats the base, giving up every character for a lasting Cash bonus. The
-- belt rolls one character every `belt.every` seconds, so a goal also waits the expected time for
-- its character to show up: that wait is priced as the Cash earned meanwhile, which buy refunds.
-- Steals, trades, offline pay and the daily streak are left out (the curve must stand alone).
-- Uses the template's own Rules so the sim and the game cannot drift apart.
local Collectibles = require("../../../packages/framework/src/Collectibles")
local Rebirth = require("../../../packages/framework/src/Rebirth")
local Rules = require("../../../templates/collector/src/shared/Rules")

local Model = {}

local function owns(_passId: number): boolean
	return false
end

-- Places a new character over the weakest placed one once every base slot is full.
local function place(state: any, id: string)
	local data, weakest = state.data, nil
	local placed = 0
	for uid, item in data.inventory do
		placed += 1
		local income = state.collection.byId[item.id].income
		if not weakest or income < state.collection.byId[data.inventory[weakest].id].income then
			weakest = uid
		end
	end
	if placed >= state.config.base.slots then
		data.inventory[weakest] = nil
	end
	data.nextUid += 1
	data.inventory[`u{data.nextUid}`] = { id = id, equipped = true }
	Rules.discover(data)
end

-- Expected seconds until `item` rolls onto the belt: a rarity by weight, then one of its kind.
local function beltWait(state: any, item: any): number
	local collection = state.collection
	local rarity = 0
	for _, entry in collection.rarities do
		rarity = if entry.name == item.rarity then entry.weight else rarity
	end
	local chance = rarity / collection.totalWeight / #collection.byRarity[item.rarity]
	return state.config.belt.every / chance
end

function Model.start(config: any, _player: any): any
	local collection = Collectibles.new(config.collection)
	local state = { config = config, collection = collection, data = Rules.defaults(config) }
	-- Onboarding's guarantee pays for the cheapest priced character, placed on the first step.
	local cheapest
	for _, item in config.collection.collectibles do
		if item.value > 0 and (not cheapest or item.value < cheapest.value) then
			cheapest = item
		end
	end
	state.balance = 0
	place(state, cheapest.id)
	return state
end

function Model.income(state: any): number
	local bonus = Rules.bonus(state.config, state.data, owns, 0)
	return Rules.income(state.collection, state.data, {}, bonus)
end

function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	local placed, weakest = 0, math.huge
	for _, item in data.inventory do
		placed += 1
		weakest = math.min(weakest, state.collection.byId[item.id].income)
	end
	weakest = if placed < config.base.slots then -1 else weakest
	local rate = Model.income(state)
	for _, item in config.collection.collectibles do
		if item.income > weakest and (item.rebirths or 0) <= (data.rebirths or 0) then
			local cost = math.max(state.balance, item.value) + rate * beltWait(state, item)
			table.insert(goals, {
				name = `buy {item.id}`,
				cost = cost,
				buy = function(s)
					s.balance += cost - item.value -- only the price is spent; the wait's Cash is kept
					place(s, item.id)
				end,
			})
		end
	end
	local rebirths = data.rebirths or 0
	table.insert(goals, {
		name = `rebirth {rebirths + 1}`,
		cost = Rebirth.cost(config.rebirth, rebirths),
		rebirth = true,
		buy = function(s)
			s.data.rebirths = rebirths + 1
			s.data.inventory, s.balance = {}, 0
			-- A free character (value 0) on the belt restarts the base; none leaves it idle.
			for _, item in config.collection.collectibles do
				if item.value == 0 then
					place(s, item.id)
					break
				end
			end
		end,
	})
	return goals
end

return Model
