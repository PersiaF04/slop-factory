--!strict
-- Pure rpg combat: ability cooldowns and mana, damage after armour, enemy health and the
-- level gate on zones. The server owns every number; clients only ask to use an ability.

local Rules = require("./Rules")

local Combat = {}

local function find(list: { any }, id: any): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- Uses an ability for a character at time `now` (seconds). `state` is the live, unsaved
-- { mana, cooldowns } the server keeps per player. Returns the ability, or nil and why.
function Combat.use(config: any, data: any, state: any, id: any, now: number): (any, string?)
	local ability = find(config.abilities, id)
	if ability == nil or ability.class ~= data.class then
		return nil, "unknown"
	end
	if now < (state.cooldowns[id] or 0) then
		return nil, "cooldown"
	end
	if state.mana < ability.mana then
		return nil, "mana"
	end
	state.mana -= ability.mana
	state.cooldowns[id] = now + ability.cooldown
	return ability, nil
end

-- Damage dealt: ability power times the attacker's power, cut by the target's reduction.
function Combat.damage(ability: any, power: number, reduction: number): number
	return math.max(1, math.floor(ability.power * power * (1 - reduction)))
end

-- A fresh enemy; hit() returns true on the blow that kills it (once).
function Combat.spawn(config: any, id: string): any
	local enemy = find(config.enemies, id)
	assert(enemy, `unknown enemy {id}`)
	return {
		id = id,
		health = enemy.health,
		xp = enemy.xp,
		damage = enemy.damage,
		drop = enemy.drop,
	}
end

function Combat.hit(enemy: any, amount: number): boolean
	if enemy.health <= 0 then
		return false
	end
	enemy.health = math.max(0, enemy.health - amount)
	return enemy.health == 0
end

-- Whether the character's level opens a zone.
function Combat.zoneOpen(config: any, data: any, id: any): boolean
	local zone = find(config.zones, id)
	return zone ~= nil and data.level >= zone.level
end

-- Live state for a character entering the world: full mana, nothing on cooldown.
function Combat.state(config: any, data: any): any
	return { mana = Rules.derived(config, data).maxMana, cooldowns = {} }
end

-- Kill combo (#295 momentum): a kill within `window` seconds of the last one grows the chain
-- by one, up to `max`; each link is +`step` XP on the killer's own share. A gap only resets the
-- chain, nothing is lost. `state` is the live combat state; returns the chain and multiplier.
Combat.COMBO = { window = 8, step = 0.1, max = 5 }
function Combat.combo(state: any, now: number): (number, number)
	local combo = Combat.COMBO
	local kept = state.lastKill ~= nil and now - state.lastKill <= combo.window
	state.combo = if kept then math.min(combo.max, (state.combo or 0) + 1) else 0
	state.lastKill = now
	return state.combo, 1 + combo.step * state.combo
end

-- Mana back over `seconds` at scaling.mana.regen per second, never above `pool`.
function Combat.regen(config: any, state: any, pool: number, seconds: number)
	state.mana = math.min(pool, state.mana + config.scaling.mana.regen * seconds)
end

return Combat
