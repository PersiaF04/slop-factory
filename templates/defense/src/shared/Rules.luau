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

return Rules
