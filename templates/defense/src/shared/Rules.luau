--!strict
-- Pure tower defence rules shared by server and client (the client only uses them for display).

local Rules = {}

function Rules.byId(list: { any }, id: string): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- Wave `n` (from 1) on a difficulty: the enemies to spawn, in order, each `spacing` seconds
-- apart. Health scales by `health ^ (n - 1)` and the difficulty; speed by `speed ^ (n - 1)`.
-- Every `bossEvery`-th wave ends with each boss enemy. Normal enemies alternate in spec order.
function Rules.wave(config: any, n: number, difficultyId: string): { any }
	local difficulty = Rules.byId(config.difficulties, difficultyId)
	assert(difficulty, `unknown difficulty {difficultyId}`)
	local waves = config.waves
	local healthScale = waves.health ^ (n - 1) * difficulty.health
	local speedScale = waves.speed ^ (n - 1)
	local normal, bosses = {}, {}
	for _, enemy in config.enemies do
		table.insert(if enemy.boss then bosses else normal, enemy)
	end
	local list = {}
	local function add(enemy: any)
		table.insert(list, {
			id = enemy.id,
			health = math.ceil(enemy.health * healthScale),
			speed = enemy.speed * speedScale,
			reward = math.floor(enemy.reward * difficulty.reward),
			at = #list * waves.spacing,
		})
	end
	for i = 1, waves.count + (n - 1) * waves.countGrowth do
		add(normal[(i - 1) % #normal + 1])
	end
	if n % waves.bossEvery == 0 then
		for _, boss in bosses do
			add(boss)
		end
	end
	return list
end

-- Shared lives for a match on a difficulty.
function Rules.lives(config: any, difficultyId: string): number
	local difficulty = Rules.byId(config.difficulties, difficultyId)
	return if difficulty then difficulty.lives else config.match.lives
end

-- Length of a path of { x, z } points.
function Rules.pathLength(path: { { number } }): number
	local length = 0
	for i = 2, #path do
		length += math.sqrt((path[i][1] - path[i - 1][1]) ^ 2 + (path[i][2] - path[i - 1][2]) ^ 2)
	end
	return length
end

-- The point (x, z) `distance` along the path, clamped to its ends.
function Rules.pointAt(path: { { number } }, distance: number): (number, number)
	local left = math.max(distance, 0)
	for i = 2, #path do
		local a, b = path[i - 1], path[i]
		local segment = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		if left <= segment and segment > 0 then
			local f = left / segment
			return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f
		end
		left -= segment
	end
	local last = path[#path]
	return last[1], last[2]
end

-- The enemy a unit at (x, z) shoots, among `enemies` ({ uid, x, z, progress, health }) within
-- `range`: "first" is furthest along the path, "strongest" has the most health, "closest" is
-- nearest the unit. Ties go to the one furthest along. Nil when none is in range.
function Rules.target(enemies: { any }, x: number, z: number, range: number, mode: string): any
	local best, bestScore = nil, -math.huge
	for _, enemy in enemies do
		local distance = math.sqrt((enemy.x - x) ^ 2 + (enemy.z - z) ^ 2)
		if distance <= range then
			local score = if mode == "strongest"
				then enemy.health
				elseif mode == "closest" then -distance
				else enemy.progress
			if score > bestScore or (score == bestScore and enemy.progress > best.progress) then
				best, bestScore = enemy, score
			end
		end
	end
	return best
end

-- The ids of a list of spec entries, for remote argument checks (Validate.oneOf).
function Rules.ids(list: { any }): { string }
	local ids = {}
	for _, entry in list do
		table.insert(ids, entry.id)
	end
	return ids
end

Rules.MODES = { "first", "strongest", "closest" }

-- A fresh match: each player's in-match cash, shared lives, no towers yet.
function Rules.newMatch(config: any, difficultyId: string, players: { any }): any
	local cash = {}
	for _, player in players do
		cash[player] = config.match.cash
	end
	return { cash = cash, lives = Rules.lives(config, difficultyId), towers = {}, nextUid = 0 }
end

-- Places a unit from the player's loadout on a free build spot, paid from their match cash.
function Rules.place(
	config: any,
	match: any,
	owner: any,
	loadout: { string },
	unitId: string,
	spot: number
): (string?, string?)
	local unit = Rules.byId(config.collection.collectibles, unitId)
	if not unit or not table.find(loadout, unitId) then
		return nil, "not in loadout"
	elseif not config.map.spots[spot] then
		return nil, "no such spot"
	end
	for _, tower in match.towers do
		if tower.spot == spot then
			return nil, "spot taken"
		end
	end
	if (match.cash[owner] or 0) < unit.cost then
		return nil, "not enough cash"
	end
	match.cash[owner] -= unit.cost
	match.nextUid += 1
	local uid = `t{match.nextUid}`
	match.towers[uid] = { owner = owner, unit = unitId, spot = spot, level = 0, mode = "first" }
	return uid, nil
end

-- Buys the tower's next upgrade; only its owner can.
function Rules.upgrade(config: any, match: any, owner: any, uid: string): (boolean, string?)
	local tower = match.towers[uid]
	local unit = tower and Rules.byId(config.collection.collectibles, tower.unit)
	local nextUpgrade = unit and unit.upgrades[tower.level + 1]
	if not tower or tower.owner ~= owner or not nextUpgrade then
		return false, "can't upgrade"
	elseif (match.cash[owner] or 0) < nextUpgrade.cost then
		return false, "not enough cash"
	end
	match.cash[owner] -= nextUpgrade.cost
	tower.level += 1
	return true, nil
end

function Rules.setMode(match: any, owner: any, uid: string, mode: string): boolean
	local tower = match.towers[uid]
	if tower and tower.owner == owner and table.find(Rules.MODES, mode) then
		tower.mode = mode
		return true
	end
	return false
end

-- A tower's range, damage and fire rate: the unit's base stats plus its bought upgrades;
-- damage is then scaled by `damageBonus` (unit levels from the meta game).
function Rules.stats(config: any, tower: any, damageBonus: number): any
	local unit = Rules.byId(config.collection.collectibles, tower.unit)
	local stats = { range = unit.range, damage = unit.damage, fireRate = unit.fireRate }
	for level = 1, tower.level do
		for key, add in unit.upgrades[level] do
			if key ~= "cost" then
				stats[key] += add
			end
		end
	end
	stats.damage *= 1 + damageBonus
	return stats
end

-- HUD status line from a match snapshot (Sim.snapshot) for the player with id `me`.
function Rules.status(snapshot: any, me: string): string
	if snapshot.result then
		return if snapshot.result == "won" then "Victory!" else "Defeat"
	end
	return `Wave {snapshot.wave}  Lives {snapshot.lives}  ${snapshot.cash[me] or 0}`
end

-- What tapping a build spot does: place the selected unit on a free spot, upgrade your own
-- tower, or nothing. The label shows the price; the server re-checks everything.
function Rules.spotAction(
	config: any,
	snapshot: any,
	me: string,
	spot: number,
	selected: string
): any
	for uid, tower in snapshot.towers do
		if tower.spot == spot then
			local unit = Rules.byId(config.collection.collectibles, tower.unit)
			local nextUpgrade = unit.upgrades[tower.level + 1]
			if tower.owner ~= me or not nextUpgrade then
				return { kind = "none", label = `{unit.name} L{tower.level}` }
			end
			return { kind = "upgrade", uid = uid, label = `Upgrade {unit.name} ${nextUpgrade.cost}` }
		end
	end
	local unit = Rules.byId(config.collection.collectibles, selected)
	return { kind = "place", label = `Place {unit.name} ${unit.cost}` }
end

-- Roll sources for the paid random items gate (tests/OddsGate.spec): the summon.
function Rules.rollSources(config: any): { any }
	return require("./Meta").rollSources(config)
end

return Rules
