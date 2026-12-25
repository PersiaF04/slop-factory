-- Simulator genre model for the economy simulator: train in the best open zone, buy zones, hatch
-- eggs while a hatch can still improve the equipped pets, buy training upgrades (reset on rebirth),
-- rebirth for a lasting multiplier.
-- Uses the template's own Rules so the sim and the game cannot drift apart.
local Multipliers = require("../../../packages/framework/src/Multipliers")
local Rebirth = require("../../../packages/framework/src/Rebirth")
local Rules = require("../../../templates/simulator/src/shared/Rules")

local Model = {}

-- Seeded roll over the rarity weights, then a collectible of that rarity: same run, same report.
local function roller(config: any): () -> number
	local seed, total = 7, 0
	for _, rarity in config.collection.rarities do
		total += rarity.weight
	end
	return function()
		seed = (seed * 1103515245 + 12345) % 2147483648
		local high = seed // 65536 -- the LCG's low bits repeat quickly
		local pick, chosen = high % total, nil
		for _, rarity in config.collection.rarities do
			pick -= rarity.weight
			if pick < 0 then
				chosen = rarity.name
				break
			end
		end
		local pool = {}
		for _, item in config.collection.collectibles do
			if item.rarity == chosen then
				table.insert(pool, item.bonus or 0)
			end
		end
		return if #pool > 0 then pool[high % #pool + 1] else 0
	end
end

function Model.start(config: any, player: any): any
	return {
		config = config,
		balance = 0,
		rebirths = 0,
		upgrade = 0,
		zones = {},
		pets = {}, -- equipped bonuses, best first (players drop the rest, so capacity is ignored)
		clicks = math.min(player.clicksPerSecond, 1 / config.train.cooldown),
		roll = roller(config),
	}
end

local function bestZone(state: any): string
	local best = state.config.zones[1]
	for _, zone in state.config.zones do
		if
			Rules.isUnlocked(state.config, { zones = state.zones }, zone.id)
			and zone.bonus > best.bonus
		then
			best = zone
		end
	end
	return best.id
end

function Model.income(state: any): number
	local data = { rebirths = state.rebirths, upgrade = state.upgrade }
	local stack = Rules.stack(state.config, data, state.pets, 0)
	return Rules.trainGain(state.config, bestZone(state), Multipliers.total(stack)) * state.clicks
end

function Model.goals(state: any): { any }
	local config, goals = state.config, {}
	for _, zone in config.zones do
		if not Rules.isUnlocked(config, { zones = state.zones }, zone.id) then
			table.insert(goals, {
				name = `zone {zone.id}`,
				cost = zone.cost,
				buy = function(s)
					s.zones[zone.id] = true
				end,
			})
		end
	end
	local top = 0
	for _, item in config.collection.collectibles do
		top = math.max(top, item.bonus or 0)
	end
	if #state.pets < config.inventory.slots or state.pets[#state.pets] < top then
		table.insert(goals, {
			name = config.egg.name,
			cost = config.egg.cost,
			buy = function(s)
				table.insert(s.pets, s.roll())
				table.sort(s.pets, function(a, b)
					return a > b
				end)
				s.pets[config.inventory.slots + 1] = nil
			end,
		})
	end
	table.insert(goals, {
		name = `{config.upgrade.name} {state.upgrade + 1}`,
		cost = Rules.upgradeCost(config, state.upgrade),
		buy = function(s)
			s.upgrade += 1
		end,
	})
	table.insert(goals, {
		name = `rebirth {state.rebirths + 1}`,
		cost = Rebirth.cost(config.rebirth, state.rebirths),
		rebirth = true,
		buy = function(s)
			s.rebirths += 1
			s.balance, s.upgrade = 0, 0
		end,
	})
	return goals
end

return Model
