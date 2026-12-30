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
Defence.MODIFIER_EVERY = 3 -- every 3rd endless wave rolls a modifier
Defence.LIVE_BUDGET = 40 -- matches DefenceWorld.POOL / DefenceDrones.BODIES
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
-- `speed` is studs a second along a DefenceLayout route: a scout walks the main route in
-- about 40 s, and every type keeps its pace relative to the scout.
Defence.ENEMIES = {
	scout = { speed = 11.5, hpMul = 0.6 },
	runner = { speed = 16.4, hpMul = 0.5 },
	plated = { speed = 6.6, hpMul = 2.2, armour = 2 },
	glider = { speed = 9.9, hpMul = 0.9, flying = true },
	mite = { speed = 13.1, hpMul = 0.35, splits = 2 },
	aegis = { speed = 8.2, hpMul = 1.4, shield = 30 },
	medic = { speed = 9.0, hpMul = 0.9, heal = 0.1, healRadius = 4 },
	walker = { speed = 4.9, hpMul = 8, boss = true },
}

export type Modifier = { hp: number?, speed: number?, count: number?, armour: number? }

Defence.MODIFIER_ORDER = { "armoured", "swift", "swarm" }
Defence.MODIFIERS = {
	armoured = { hp = 1.4, armour = 2 },
	swift = { speed = 1.25, hp = 0.9 },
	swarm = { count = 1.5, hp = 0.75 },
} :: { [string]: Modifier }

local maxSpeed = 0
for _, enemy: any in Defence.ENEMIES do
	maxSpeed = math.max(maxSpeed, enemy.speed)
end
Defence.MAX_SPEED = maxSpeed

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

-- Deterministic endless wave modifier: nil on tuned waves and off-cadence waves, otherwise
-- maps caller-supplied roll (0..1) into MODIFIER_ORDER with no internal randomness.
function Defence.modifier(wave: number, roll: number?): string?
	local endless = wave - #Defence.WAVES
	if not roll or endless <= 0 or endless % Defence.MODIFIER_EVERY ~= 0 then
		return nil
	end
	local order = Defence.MODIFIER_ORDER
	local idx = math.min(math.floor(math.clamp(roll :: number, 0, 1) * #order) + 1, #order)
	return order[idx]
end

-- A drone's hit points on a wave: the curve grows every wave but never past ENDLESS_CAP,
-- so endless runs stay readable instead of ballooning into bullet sponges.
function Defence.enemyHp(wave: number, typeId: string, modKey: string?): number
	local mul = (Defence.ENEMIES[typeId] or {}).hpMul
	if not mul then
		return 0
	end
	local mod = if modKey then Defence.MODIFIERS[modKey] else nil
	local modHp = if mod and mod.hp then mod.hp else 1
	local curve = Defence.BASE_HP * Defence.HP_GROWTH ^ (math.min(wave, Defence.ENDLESS_CAP) - 1)
	return math.floor(curve * mul * modHp)
end

-- A drone's march speed, scaled by a wave modifier and capped at the existing top speed.
function Defence.enemySpeed(typeId: string, modKey: string?): number
	local enemy = Defence.ENEMIES[typeId]
	if not enemy then
		return 0
	end
	local mod = if modKey then Defence.MODIFIERS[modKey] else nil
	local speed = enemy.speed * (if mod and mod.speed then mod.speed else 1)
	return math.min(speed, Defence.MAX_SPEED)
end

-- The spawn runs for a wave: the tuned table through wave 30, then generated runs that add
-- bodies (not hit points) as the endless counter climbs. Bosses still land every 5th.
-- Returns `(runs, modifierKey)` when an endless modifier lands.
function Defence.spawnList(wave: number, roll: number?): ({ { any } }, string?)
	if Defence.WAVES[wave] then
		return Defence.WAVES[wave], nil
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
	local modKey = Defence.modifier(wave, roll)
	local mod = if modKey then Defence.MODIFIERS[modKey] else nil
	if mod and mod.count then
		local total = 0
		for _, entry in list do
			entry[2] = math.max(1, math.floor(entry[2] * mod.count + 0.5))
			total += entry[2]
		end
		if total > Defence.LIVE_BUDGET then
			local scale = Defence.LIVE_BUDGET / total
			local capped = 0
			for _, entry in list do
				entry[2] = math.max(1, math.floor(entry[2] * scale))
				capped += entry[2]
			end
			for i = #list, 1, -1 do
				if capped <= Defence.LIVE_BUDGET then
					break
				end
				local trim = math.min(list[i][2] - 1, capped - Defence.LIVE_BUDGET)
				list[i][2] -= trim
				capped -= trim
			end
		end
	end
	return list, modKey
end

Defence.REWARD_PER_WAVE = 15 -- run reward: wave reached times this many Breeze
Defence.TICKET_WAVES = { 10, 20, 30 } -- a critter egg ticket at each milestone
Defence.TITLE_WAVE = 30 -- clearing the last tuned wave grants the run title

-- Towers are critter species, attacking in their look's style (issue names the four).
-- `kind` drives Defence.hits; `air` towers can see flying drones. `range` is board studs
-- from the tower's pad: 16-30 on the 180 x 140 plateau, so every pad covers path.
Defence.TOWERS = {
	gale_moth = { kind = "slow", dps = 6, range = 18, slow = 0.3, slowFor = 1.5, air = true },
	thunder_ray = { kind = "chain", dps = 14, range = 20, chain = 3, falloff = 0.5, air = true },
	puff_sprite = { kind = "splash", dps = 9, range = 16, radius = 2.5 },
	leaf_glider = { kind = "single", dps = 10, range = 28 },
}

-- A tower's damage per second: its species table scaled by the critter's level and the
-- collection rarity bonus (the same multiplier pets show as `bonus`).
function Defence.towerDps(towerId: string, level: number, rarityBonus: number): number
	local tower = Defence.TOWERS[towerId]
	if not tower then
		return 0
	end
	return tower.dps * (1 + 0.1 * math.max(level - 1, 0)) * (1 + rarityBonus)
end

-- One volley from a tower (its id, or a species table such as DefenceForks.tower gives): which
-- drones in `pack` take it and for how much. `pack` entries
-- carry `dist` (studs from the tower), `flying`, and for splash maths `fromTarget` (studs
-- from the struck drone). Returns `{ { enemy, damage, slow? } }` in strike order.
function Defence.hits(towerOrId: string | { [string]: any }, target: any, pack: { any }): { any }
	local tower: any = if type(towerOrId) == "string" then Defence.TOWERS[towerOrId] else towerOrId
	if not tower or (target.flying and not tower.air) then
		return {}
	end
	if tower.kind == "slow" then
		return { { enemy = target, damage = tower.dps, slow = { tower.slow, tower.slowFor } } }
	end
	if tower.kind == "chain" then
		local struck = { { enemy = target, damage = tower.dps } }
		local chained = 1
		for _, enemy in pack do
			if chained >= tower.chain then
				break
			end
			if
				enemy ~= target
				and enemy.dist <= tower.range
				and not (enemy.flying and not tower.air)
			then
				chained += 1
				table.insert(
					struck,
					{ enemy = enemy, damage = tower.dps * tower.falloff ^ chained }
				)
			end
		end
		return struck
	end
	if tower.kind == "splash" then
		local struck = {}
		for _, enemy in pack do
			local inRadius = enemy == target or (enemy.fromTarget or math.huge) <= tower.radius
			if inRadius and not (enemy.flying and not tower.air) then
				table.insert(struck, { enemy = enemy, damage = tower.dps })
			end
		end
		return struck
	end
	return { { enemy = target, damage = tower.dps } } -- leaf glider: one long bolt
end

-- Apply one strike's damage to a drone's state: `shield` soaks before `armour` trims every
-- hit, then `hp` drops. Returns the hull damage that actually landed (for pooling and fx).
function Defence.apply(enemy: any, amount: number): number
	if (enemy.shield or 0) > 0 then
		local soak = math.min(enemy.shield, amount)
		enemy.shield -= soak
		amount -= soak
	end
	local dealt = math.max(0, amount - (enemy.armour or 0))
	enemy.hp -= dealt
	return dealt
end

-- Run rewards by the wave reached, server-authoritative: Breeze for every wave held, an
-- egg ticket at each TICKET_WAVES milestone, and the title for clearing the tuned set.
function Defence.reward(wave: number): { breeze: number, ticket: boolean, title: boolean }
	return {
		breeze = wave * Defence.REWARD_PER_WAVE,
		ticket = table.find(Defence.TICKET_WAVES, wave) ~= nil,
		title = wave >= Defence.TITLE_WAVE,
	}
end

-- In-run economy: placing costs by species power, upgrading to the next level costs more
-- the higher it climbs. Both are in-run Breeze, never the save's wallet.
function Defence.placementCost(towerId: string, speciesBonus: number): number
	local tower = Defence.TOWERS[towerId]
	return tower and math.floor(40 + 60 * (speciesBonus or 0)) or math.huge
end

function Defence.upgradeCost(towerId: string, level: number): number
	return Defence.TOWERS[towerId] and 30 * (level + 1) or math.huge
end

-- The guided first run (#1611 brief section 1): solo and scripted. Wave 1 waits for a critter on
-- the lit pad (DefenceLayout pad 5, #1704), wave 2 for GO, then wave 3 ends it.
Defence.TUTORIAL = {
	pad = 5,
	waves = { { { "scout", 3 } }, { { "scout", 4 } }, { { "scout", 6 } } } :: { { { any } } },
	speed = 6.6, -- studs/s cap for tutorial scouts: about 70 s down the 460-stud main route
	buyFor = 10, -- seconds "buy" shows before GO lights, so no tutorial waits on a purchase
}

-- The run HUD's strings (#1611 Part 4): every number is the server's.
Defence.TEXT = {
	wave = "Wave %d",
	bossWave = "Wave %d · BOSS", -- the wave banner on boss waves (#2034)
	lives = "Anchor ♥ %d",
	breeze = "%s Breeze",
	go = "GO!",
	count = "GO! %d",
	early = "+%d Breeze",
	done = "The Anchor held!",
	lost = "The seam tore loose…",
	-- The edge HUD's second slice: the next-wave preview, the pace chips and the boss bar.
	next = "Next: %s",
	run = "%d %s",
	-- The build-break preview's chip row: "×N" per drone run, the accent BOSS tab on boss
	-- waves, "+N" once a wave sends more kinds than the row's four cells hold.
	times = "×%d",
	boss = "BOSS",
	more = "+%d",
	drones = {
		scout = "Scout",
		runner = "Runner",
		plated = "Plated",
		glider = "Glider",
		mite = "Mite",
		aegis = "Aegis",
		medic = "Medic",
		walker = "Sovereign Walker",
	},
	pace = "%d×",
	vote = "Vote to skip",
	voted = "Skip %d/%d",
	-- The guided run's hint per DefenceSync step (<= 8 words each; "done" shows none).
	tutorial = {
		place = "Put a critter here",
		watch = "Drones want the Anchor",
		buy = "Breeze buys more critters",
		go = "Call early for bonus Breeze",
	},
}

-- The Quit chip and its confirm card (playtest, 12-30).
Defence.TEXT.quit = {
	button = "Quit",
	ask = "Leave this run?",
	yes = "Quit",
	no = "Stay",
}

-- The placement tray's strings (#1611 redesign): the card row over a pad.
Defence.TEXT.tray = {
	pick = "Pick a critter",
	level = "Lv %d · %s",
	place = "Place",
	cancel = "Cancel",
	empty = "No critters equipped",
	equip = "Equip critters",
	hint = "%s to place",
}

-- On the island (#1893): inside the arena model's bounding box (whatever arena is built,
-- today's island or the redesign's plateau) plus a 14 stud lip for the pad and ramp, within
-- 24 studs up or down. A box, not a circle: the 180 x 141 arena's join pad sits near a
-- corner, 0.6 studs inside the old radius, so a landing wobble cleared the session (#1932).
-- The client's HUD gate and the server's session attribute share it.
function Defence.onIsland(centre: Vector3, size: Vector3, at: Vector3): boolean
	local lip = 14
	return math.abs(at.X - centre.X) <= size.X / 2 + lip
		and math.abs(at.Z - centre.Z) <= size.Z / 2 + lip
		and math.abs(at.Y - centre.Y) < 24
end

return Defence
