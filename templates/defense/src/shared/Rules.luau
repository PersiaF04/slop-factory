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

return Rules
