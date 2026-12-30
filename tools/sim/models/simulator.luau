-- Simulator genre model for the economy simulator: train in the best open zone, buy zones (once
-- their rebirths are reached), hatch any owned zone's egg while a hatch can still improve the
-- equipped pets, buy training upgrades (reset on rebirth),
-- rebirth for a lasting multiplier.
-- Uses the template's own Rules so the sim and the game cannot drift apart.
local Multipliers = require("../../../packages/framework/src/Multipliers")
local Rebirth = require("../../../packages/framework/src/Rebirth")
local Rules = require("../../../templates/simulator/src/shared/Rules")

local Model = {}

-- The rarest odds of one pet a greedy player still hatches for (1%).
Model.CHASE = 0.01

-- Seeded roll over one egg's rarity weights, then (a second draw, as Collectibles.roll) a
-- collectible of that rarity: same run, same report. `pool` is Rules.eggPool's shape.
local function roller(pool: any): () -> number
	local seed, total = 7, 0
	for _, rarity in pool.rarities do
		total += rarity.weight
	end
	local function draw(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed // 65536 -- the LCG's low bits repeat quickly
	end
	return function()
		local pick, chosen = draw() / 32768 * total, nil -- a unit draw scaled by the weights
		for _, rarity in pool.rarities do
			pick -= rarity.weight
			if pick < 0 then
				chosen = rarity.name
				break
			end
		end
		local bonuses = {}
		for _, item in pool.collectibles do
			if item.rarity == chosen then
				table.insert(bonuses, item.bonus or 0)
			end
		end
		return if #bonuses > 0 then bonuses[draw() % #bonuses + 1] else 0
	end
end

function Model.start(config: any, player: any): any
	-- Per-egg facts are pure on the config: the egg list, its pool's seeded roll and the best
	-- bonus a pet can still chase. goals() runs once an unlock (~27k times on a week), so
	-- they are computed here, not per call (#1756). A pet whose own odds are under
	-- Model.CHASE (a Mythic) is a lottery, not a step the curve waits on.
	local rolls, eggs, tops = {}, {}, {}
	for _, egg in Rules.eggs(config) do
		local pool = Rules.eggPool(config, egg.id)
		rolls[egg.id] = roller(pool)
		local top, total, count = 0, 0, {}
		for _, rarity in pool.rarities do
			total += rarity.weight
		end
		for _, item in pool.collectibles do
			count[item.rarity] = (count[item.rarity] or 0) + 1
		end
		for _, item in pool.collectibles do
			for _, rarity in pool.rarities do
				local odds = rarity.weight / total / count[item.rarity]
				if rarity.name == item.rarity and odds >= Model.CHASE then
					top = math.max(top, item.bonus or 0)
				end
			end
		end
		tops[egg.id] = top
		table.insert(eggs, egg)
	end
	local zones = {}
	local state = {
		config = config,
		balance = 0,
		rebirths = 0,
		upgrade = 0,
		zones = zones,
		-- Scratch views reused every tick; buys mutate zones/pets in place, so they stay
		-- true. Rules.isUnlocked/stack/eggCost only read them, nothing retains them (#1756).
		owned = { zones = zones },
		data = { rebirths = 0, upgrade = 0 },
		eggData = { hatched = 0 },
		pets = {}, -- equipped bonuses, best first (players drop the rest, so capacity is ignored)
		clicks = math.min(player.clicksPerSecond, 1 / config.train.cooldown),
		rolls = rolls, -- one seeded roll per egg
		eggs = eggs,
		tops = tops,
		-- Goal rows are built once here and reused: goals() runs once a buy (~27k times on
		-- a week), and row identity + buy closures never change — only inclusion, egg cost
		-- and the upgrade/rebirth labels do, so goals() patches those in place (#1756).
		zoneGoals = {},
		eggGoals = {},
		upgradeGoal = {
			buy = function(s)
				s.upgrade += 1
			end,
		},
		rebirthGoal = {
			rebirth = true,
			buy = function(s)
				s.rebirths += 1
				s.balance, s.upgrade = 0, 0
			end,
		},
		goals = {}, -- the scratch list goals() refills each call
	}
	for _, zone in config.zones do
		state.zoneGoals[zone.id] = {
			name = `zone {zone.id}`,
			cost = zone.cost,
			buy = function(s)
				s.zones[zone.id] = true
			end,
		}
	end
	for _, egg in eggs do
		state.eggGoals[egg.id] = {
			name = egg.name,
			buy = function(s)
				table.insert(s.pets, s.rolls[egg.id]())
				table.sort(s.pets, function(a, b)
					return a > b
				end)
				s.pets[config.inventory.slots + 1] = nil
			end,
		}
	end
	return state
end

local function bestZone(state: any): string
	local best = state.config.zones[1]
	for _, zone in state.config.zones do
		if Rules.isUnlocked(state.config, state.owned, zone.id) and zone.bonus > best.bonus then
			best = zone
		end
	end
	return best.id
end

function Model.income(state: any): number
	local data = state.data
	data.rebirths, data.upgrade = state.rebirths, state.upgrade
	local stack = Rules.stack(state.config, data, state.pets, 0)
	return Rules.trainGain(state.config, bestZone(state), Multipliers.total(stack)) * state.clicks
end

function Model.goals(state: any): { any }
	local config, goals = state.config, state.goals
	table.clear(goals) -- the engine never keeps the list past one iteration
	local owned = state.owned
	for _, zone in config.zones do
		local gated = state.rebirths < (zone.rebirths or 0) -- not for sale yet: no goal
		if not gated and not Rules.isUnlocked(config, owned, zone.id) then
			table.insert(goals, state.zoneGoals[zone.id])
		end
	end
	-- Each egg in an owned zone, while one of its pets could still beat the worst one equipped.
	local eggData = state.eggData
	eggData.hatched = #state.pets
	local full = #state.pets >= config.inventory.slots
	for _, egg in state.eggs do
		local room = not full or state.pets[#state.pets] < state.tops[egg.id]
		if room and Rules.isUnlocked(config, owned, egg.id) then
			local row = state.eggGoals[egg.id]
			-- A new save's first hatch is cheap (Rules.eggCost, #888); no pet yet means none.
			row.cost = Rules.eggCost(config, egg, eggData)
			table.insert(goals, row)
		end
	end
	local upgrade, rebirth = state.upgradeGoal, state.rebirthGoal
	upgrade.name = `{config.upgrade.name} {state.upgrade + 1}`
	upgrade.cost = Rules.upgradeCost(config, state.upgrade)
	table.insert(goals, upgrade)
	rebirth.name = `rebirth {state.rebirths + 1}`
	rebirth.cost = Rebirth.cost(config.rebirth, state.rebirths)
	table.insert(goals, rebirth)
	return goals
end

return Model
