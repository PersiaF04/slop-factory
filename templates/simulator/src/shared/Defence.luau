--!strict
-- Critter Defence (#1611): shared wave tables for the minigame-pad defence session. The
-- player's own critters are the towers — placing one never unequips it — and Iron
-- Sovereign's clockwork drones march a seam path to the Kite Anchor. Pure data and
-- functions: the server simulates with these, the client only draws.
--
-- Numbers are starting values for tuning on device: studs for range, seconds for slow,
-- un-multiplied Breeze for the run economy and rewards.

local Defence = {}

Defence.BOSS_EVERY = 5 -- every 5th wave fields a Sovereign walker
Defence.ENDLESS_CAP = 45 -- past the last tuned wave the HP curve stops growing here
Defence.BASE_HP = 20
Defence.HP_GROWTH = 1.12 -- per wave, before each drone type's hpMul
Defence.BUILD_BREAK = 15 -- seconds to place/upgrade before the next wave
Defence.NEXT_WAVE_BONUS = 25 -- Breeze for calling the next wave early
Defence.BREEZE_START = 120 -- in-run Breeze each player opens with
Defence.MAX_PLAYERS = 4
Defence.SHARED_LIVES = 20

-- Drone types in the march: `hpMul` rides the wave HP curve. `armour` flat-reduces every
-- hit, `shield` soaks the first damage dealt, `splits` spawns that many mites on death,
-- `heal` tops up neighbours within `healRadius` studs each second, and `flying` drones
-- skip the ground path so ground-only towers miss them.
Defence.ENEMIES = {
	scout = { speed = 1.4, hpMul = 0.6 },
	runner = { speed = 2.0, hpMul = 0.5 },
	plated = { speed = 0.8, hpMul = 2.2, armour = 2 },
	glider = { speed = 1.2, hpMul = 0.9, flying = true },
	mite = { speed = 1.6, hpMul = 0.35, splits = 2 },
	aegis = { speed = 1.0, hpMul = 1.4, shield = 30 },
	medic = { speed = 1.1, hpMul = 0.9, heal = 0.1, healRadius = 4 },
	walker = { speed = 0.6, hpMul = 8, boss = true },
}

-- Thirty tuned waves: each row lists `{ typeId, count }` runs in spawn order. Boss waves
-- end on a walker. Past this table Defence.spawnList generates the endless march.
Defence.WAVES = {
	{ { "scout", 4 } }, -- 1
	{ { "scout", 6 } },
	{ { "scout", 4 }, { "runner", 2 } },
	{ { "runner", 6 }, { "scout", 4 } },
	{ { "scout", 6 }, { "walker", 1 } }, -- 5 boss
	{ { "mite", 8 }, { "scout", 4 } },
	{ { "runner", 8 }, { "mite", 4 } },
	{ { "plated", 2 }, { "scout", 8 } },
	{ { "glider", 4 }, { "runner", 6 } },
	{ { "plated", 3 }, { "walker", 1 } }, -- 10 boss
	{ { "aegis", 3 }, { "mite", 8 } },
	{ { "glider", 6 }, { "scout", 8 } },
	{ { "medic", 1 }, { "runner", 8 }, { "mite", 4 } },
	{ { "plated", 4 }, { "glider", 4 } },
	{ { "aegis", 4 }, { "walker", 2 } }, -- 15 boss
	{ { "medic", 2 }, { "mite", 10 } },
	{ { "glider", 8 }, { "plated", 3 } },
	{ { "runner", 12 }, { "aegis", 3 } },
	{ { "medic", 2 }, { "glider", 6 }, { "plated", 3 } },
	{ { "plated", 5 }, { "walker", 2 } }, -- 20 boss
	{ { "mite", 14 }, { "medic", 2 } },
	{ { "aegis", 5 }, { "glider", 6 } },
	{ { "runner", 10 }, { "medic", 2 }, { "plated", 4 } },
	{ { "glider", 10 }, { "mite", 10 } },
	{ { "aegis", 4 }, { "medic", 2 }, { "walker", 3 } }, -- 25 boss
	{ { "plated", 6 }, { "glider", 8 }, { "runner", 6 } },
	{ { "medic", 3 }, { "mite", 12 }, { "aegis", 3 } },
	{ { "runner", 14 }, { "glider", 8 }, { "plated", 5 } },
	{ { "medic", 3 }, { "aegis", 4 }, { "plated", 4 } },
	{ { "aegis", 4 }, { "medic", 2 }, { "walker", 4 } }, -- 30 boss
} :: { { { any } } }

function Defence.isBoss(wave: number): boolean
	return wave % Defence.BOSS_EVERY == 0
end

-- A drone's hit points on a wave: the curve grows every wave but never past ENDLESS_CAP,
-- so endless runs stay readable instead of ballooning into bullet sponges.
function Defence.enemyHp(wave: number, typeId: string): number
	local mul = (Defence.ENEMIES[typeId] or {}).hpMul
	if not mul then
		return 0
	end
	local curve = Defence.BASE_HP * Defence.HP_GROWTH ^ (math.min(wave, Defence.ENDLESS_CAP) - 1)
	return math.floor(curve * mul)
end

-- The spawn runs for a wave: the tuned table through wave 30, then generated runs that add
-- bodies (not hit points) as the endless counter climbs. Bosses still land every 5th.
function Defence.spawnList(wave: number): { { any } }
	if Defence.WAVES[wave] then
		return Defence.WAVES[wave]
	end
	local extra = wave - #Defence.WAVES
	local list: { { any } } = {
		{ "runner", 8 + extra },
		{ "glider", 4 + math.floor(extra / 2) },
		{ "plated", 2 + math.floor(extra / 3) },
		{ "mite", 4 + extra },
	}
	if Defence.isBoss(wave) then
		local bossRun: { any } = { "walker", 2 + math.floor(extra / Defence.BOSS_EVERY) }
		table.insert(list, bossRun)
	end
	return list
end

return Defence
