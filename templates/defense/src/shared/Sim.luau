--!strict
-- Server-side match simulation: spawns, movement, shots, kills, cash and shared lives all
-- happen here, so clients can't fake kills or cash. The server calls `step` on a heartbeat
-- (dt scaled by match speed); big steps are split into ticks of at most TICK seconds.

local Rules = require("./Rules")

local Sim = {}
Sim.TICK = 0.1

function Sim.new(config: any, difficultyId: string, players: { any }): any
	local match = Rules.newMatch(config, difficultyId, players)
	match.difficulty, match.players = difficultyId, players
	match.wave, match.time, match.queue, match.enemies, match.nextEnemy = 0, 0, {}, {}, 0
	match.bounty = 0 -- every kill's bounty, which each co-op player earns; a share pays Coins
	match.cleared = 0 -- the last wave whose every enemy is gone, for the wave-clear moment
	match.result = nil :: string?
	return match
end

-- Starts the next wave once the last one is fully cleared.
function Sim.startWave(config: any, match: any): boolean
	if
		match.result
		or #match.queue > 0
		or next(match.enemies)
		or match.wave >= config.match.waves
	then
		return false
	end
	match.wave += 1
	for _, spawn in Rules.wave(config, match.wave, match.difficulty) do
		spawn.at += match.time
		table.insert(match.queue, spawn)
	end
	return true
end

local function tick(
	config: any,
	match: any,
	dt: number,
	damageBonus: (owner: any, unit: string) -> number,
	events: { any }
)
	match.time += dt
	while match.queue[1] and match.queue[1].at <= match.time do
		local spawn = table.remove(match.queue, 1) :: any
		match.nextEnemy += 1
		spawn.progress, spawn.maxHealth = 0, spawn.health
		match.enemies[`e{match.nextEnemy}`] = spawn
	end
	local length = Rules.pathLength(config.map.path)
	local inRange = {}
	for uid, enemy in match.enemies do
		enemy.progress += enemy.speed * dt
		if enemy.progress >= length then
			match.enemies[uid] = nil
			match.lives -= if Rules.byId(config.enemies, enemy.id).boss then 5 else 1
		else
			enemy.uid, enemy.x, enemy.z = uid, Rules.pointAt(config.map.path, enemy.progress)
			table.insert(inRange, enemy)
		end
	end
	for _, tower in match.towers do
		local stats = Rules.stats(config, tower, damageBonus(tower.owner, tower.unit))
		local spot = config.map.spots[tower.spot]
		tower.cooldown = math.max((tower.cooldown or 0) - dt, 0)
		local target = Rules.target(inRange, spot[1], spot[2], stats.range, tower.mode)
		if target and tower.cooldown == 0 then
			tower.cooldown = 1 / stats.fireRate
			target.health -= stats.damage
			if target.health <= 0 and match.enemies[target.uid] then
				match.enemies[target.uid] = nil
				table.remove(inRange, table.find(inRange, target))
				for _, player in match.players do -- co-op: every player earns the bounty
					match.cash[player] += target.reward
				end
				match.bounty += target.reward
				if Rules.byId(config.enemies, target.id).boss then
					table.insert(events, { kind = "boss-kill", detail = target.id })
				end
			end
		end
	end
	if match.lives <= 0 then
		match.result = "lost"
	elseif
		match.wave >= config.match.waves
		and #match.queue == 0
		and next(match.enemies) == nil
	then
		match.result = "won"
	end
	if
		match.result ~= "lost"
		and match.wave > match.cleared
		and #match.queue == 0
		and next(match.enemies) == nil
	then
		match.cleared = match.wave
		table.insert(events, { kind = "wave-clear", detail = tostring(match.wave) })
	end
end

-- Advances the match by `dt` seconds. `damageBonus(owner, unit)` is the unit-level bonus.
-- Returns the promo moments it saw ({ kind, detail }): each boss killed and each wave cleared.
function Sim.step(
	config: any,
	match: any,
	dt: number,
	damageBonus: (owner: any, unit: string) -> number
): { any }
	local events = {}
	local left = math.clamp(dt, 0, 5)
	while left > 0 and not match.result do
		local step = math.min(left, Sim.TICK)
		tick(config, match, step, damageBonus, events)
		left -= step
	end
	return events
end

-- What clients see of a match, with players keyed by `idOf(player)` (their UserId in game).
function Sim.snapshot(match: any, idOf: (player: any) -> string): any
	local cash, towers, enemies = {}, {}, {}
	for player, amount in match.cash do
		cash[idOf(player)] = amount
	end
	for uid, tower in match.towers do
		towers[uid] = {
			owner = idOf(tower.owner),
			unit = tower.unit,
			spot = tower.spot,
			level = tower.level,
			mode = tower.mode,
		}
	end
	for uid, enemy in match.enemies do
		enemies[uid] = {
			id = enemy.id,
			progress = enemy.progress,
			health = enemy.health,
			maxHealth = enemy.maxHealth,
		}
	end
	return {
		wave = match.wave,
		lives = match.lives,
		cash = cash,
		towers = towers,
		enemies = enemies,
		pending = #match.queue, -- enemies still to spawn this wave
		result = match.result,
	}
end

return Sim
