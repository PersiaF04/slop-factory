--!strict
-- Critter Defence run (#1611, #1893): the server-authoritative wave runner's lifecycle —
-- spawn the wave's march, drones walk the run's DefenceMaps routes (main, plus the branch
-- from the map's branchFrom on, alternating spawns), leaks drain shared lives, a cleared
-- wave counts towards the run total, zero lives ends it. Towers place anywhere the map's
-- grid allows (the v1 pads stay as a fallback) and ledges lift their reach; speeds are
-- retuned by the main route's length ratio so the longer walk keeps its time-to-Anchor.
-- Towers, heals and splash measure plateau studs between route points.
-- Shared modules live in ReplicatedStorage.Simulator in Roblox; Lune specs load source.
local Defence = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Defence)
	else require("../shared/Defence")
local DefenceLayout = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceLayout)
	else require("../shared/DefenceLayout")
local DefenceKeys = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceKeys)
	else require("../shared/DefenceKeys")
local DefenceForks = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceForks)
	else require("../shared/DefenceForks")
local DefenceMaps = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceMaps)
	else require("../shared/DefenceMaps")

local DefenceRun = {}

local PADS = {} -- DefenceLayout's build pads by PadId (the legacy fallback for place)
for _, pad in DefenceLayout.PADS do
	PADS[pad.id] = pad
end

-- Plateau studs between two points on the board.
local function apart(a: any, b: any): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- Re-reads where a drone stands from its route and distance (the v2 map; `at` also says
-- whether the point is under a tunnel).
local function locate(enemy: any, map: any)
	enemy.x, enemy.z, enemy.tunnel = DefenceMaps.at(map, enemy.route, enemy.d)
end

export type Deps = {
	players: (() -> { Player })?,
	pay: ((player: Player, amount: number) -> ())?, -- run-end Breeze through the economy
	ticket: ((player: Player) -> ())?, -- a TICKET_WAVES milestone cleared
	title: ((player: Player) -> ())?, -- the tuned set cleared
	spawned: ((id: number, typeId: string) -> ())?,
	leaked: ((id: number, typeId: string) -> ())?,
	killed: ((id: number, typeId: string) -> ())?,
	-- The guided first run (Defence.TUTORIAL): solo, scripted waves, lives never below 1;
	-- `finished` fires for its player when wave 3 is cleared.
	tutorial: boolean?,
	finished: ((player: Player) -> ())?,
	map: string?, -- a DefenceMaps.MAPS id; defaults to ORDER[1] until L5's rotation
	roll: ((wave: number) -> number)?, -- deterministic 0..1 roll for endless wave modifiers
}

DefenceRun.SPAWN_GAP = 0.8 -- seconds between drone spawns in a wave
DefenceRun.LEAK_BOSS = 5 -- shared lives a walker costs; any other drone costs 1
DefenceRun.VOLLEY = 1 -- seconds between a tower's strikes
DefenceRun.BOUNTY = 2 -- in-run Breeze per drone downed
DefenceRun.BOUNTY_BOSS = 25

function DefenceRun.new(deps: Deps)
	-- The run's board (#1893): a DefenceMaps map (meadow until L5's rotation). Drones walk its
	-- routes, towers place anywhere its grid allows; `speedScale` retunes speeds so the longer
	-- main route keeps the v1 board's time-to-Anchor.
	local map = DefenceMaps.MAPS[deps.map or DefenceMaps.ORDER[1]]
	local length = {
		main = DefenceMaps.length(map, "main"),
		branch = DefenceMaps.length(map, "branch"),
	}
	local speedScale = length.main / DefenceLayout.length("main")
	local run = {
		phase = "build", -- build | wave | done
		t = 0, -- run clock: slows and heals read it
		wave = 0, -- wave in flight (0 = none started)
		cleared = 0, -- waves beaten: rewards read this
		lives = Defence.SHARED_LIVES,
		buildLeft = Defence.BUILD_BREAK,
		breeze = {}, -- in-run Breeze per player
		towers = {} :: { [number]: any }, -- Part 2b fills it
		enemies = {}, -- { [id]: drone record }
		queue = {}, -- pending spawns, flat list of typeIds
		spawnIn = 0,
		spawned = 0, -- spawns this wave: picks each one's route
		nextId = 1,
		nextTower = 1,
		map = map,
		speedScale = speedScale,
		-- The tutorial's DefenceSync step: place | watch | buy | go | done (nil: a normal run).
		step = if deps.tutorial then "place" else nil,
		modifier = nil :: string?,
		buyLeft = 0,
	}
	local api = {}

	-- Studs a drone has still to walk: towers strike whoever is nearest the Anchor.
	local function left(enemy: any): number
		return length[enemy.route] - enemy.d
	end

	-- The route a wave's `n`th spawn walks: main, then from the map's branchFrom on every
	-- other one takes the branch.
	local function pick(wave: number, n: number): string
		return if wave >= map.branchFrom and n % 2 == 0 then "branch" else "main"
	end

	-- `route` defaults to the wave's alternation; splitlings keep their parent's route.
	function api.spawn(typeId: string, dist: number?, noSplits: boolean?, route: string?)
		local type_ = Defence.ENEMIES[typeId]
		local baseSpeed = Defence.enemySpeed(typeId, run.modifier)
		local speed = (if run.step then math.min(baseSpeed, Defence.TUTORIAL.speed) else baseSpeed)
			* speedScale
		if not route then
			run.spawned += 1
		end
		local hp = Defence.enemyHp(math.max(run.wave, 1), typeId, run.modifier)
		local mod = if run.modifier then Defence.MODIFIERS[run.modifier] else nil
		local id = run.nextId
		run.nextId += 1
		run.enemies[id] = {
			id = id,
			typeId = typeId,
			hp = hp,
			maxHp = hp,
			shield = type_.shield or 0,
			armour = (type_.armour or 0) + (if mod and mod.armour then mod.armour else 0),
			speed = speed,
			flying = type_.flying == true,
			splits = if noSplits then 0 else type_.splits or 0, -- splitlings don't resplit
			heal = type_.heal,
			healRadius = type_.healRadius or 0,
			boss = type_.boss == true,
			route = route or pick(run.wave, run.spawned),
			d = dist or 0,
			slow = 0,
			slowUntil = -1,
			tunnel = false, -- locate() keeps it true while it walks a covered stretch
		}
		locate(run.enemies[id], map)
		if deps.spawned then
			deps.spawned(id, typeId)
		end
		return id
	end

	function api.startWave()
		run.wave += 1
		run.phase = "wave"
		run.queue, run.spawned = {}, 0
		local scripted = if run.step then Defence.TUTORIAL.waves[run.wave] else nil
		local list: { { any } }, modifier: string?
		if scripted then
			list, modifier = scripted, nil
		else
			local roll = if deps.roll then deps.roll(run.wave) else nil -- none: no modifier
			list, modifier = Defence.spawnList(run.wave, roll)
		end
		run.modifier = modifier
		for _, pair in list do
			for _ = 1, pair[2] do
				table.insert(run.queue, pair[1])
			end
		end
		run.spawnIn = 0
	end

	function api.join(player: Player)
		if run.step and next(run.breeze) and run.breeze[player] == nil then
			return -- a tutorial run is solo
		elseif run.breeze[player] == nil then
			run.breeze[player] = Defence.BREEZE_START
		end
	end

	function api.leave(player: Player)
		run.breeze[player] = nil
	end

	-- The placed towers' grid cells for canPlace's tower check.
	local function spots(): { { number } }
		local out = {}
		for _, t in run.towers do
			table.insert(out, { t.x, t.z })
		end
		return out
	end

	-- Seat a critter at board (x, z) after its spot checks: deducts in-run Breeze. `uid`
	-- marks the owned critter so one critter can't hold two spots.
	local function seat(
		player: Player,
		towerId: string,
		x: number,
		z: number,
		level: number,
		bonus: number,
		uid: string?,
		pad: number?
	): boolean
		for _, tower in run.towers do
			if (pad and tower.pad == pad) or (uid and tower.uid == uid) then
				return false
			end
		end
		local cost = Defence.placementCost(towerId, bonus)
		if cost > run.breeze[player] then
			return false
		end
		run.breeze[player] -= cost
		if run.step == "place" then -- the first critter is down: wave 1 marches
			run.step = "watch"
			api.startWave()
		elseif run.step == "buy" then
			run.step = "go"
		end
		local seq = run.nextTower
		run.nextTower += 1
		run.towers[seq] = {
			towerId = towerId,
			level = level,
			bonus = bonus,
			pad = pad,
			x = x,
			z = z,
			h = DefenceMaps.heightAt(map, x, z), -- ledges lift its reach (the volley reads it)
			cd = 0,
			owner = player,
			uid = uid,
			mode = "first", -- DefenceForks.MODES: who it aims at
			spent = cost, -- in-run Breeze in it, for the sell refund
			fork = nil :: string?,
		}
		return true
	end

	-- The legacy pad fallback: a PadId resolves to its blessed spot — the v1 pads stay
	-- placeable while the old arena stands, even where the new routes run over them.
	function api.place(
		player: Player,
		towerId: string,
		padId: number,
		level: number,
		bonus: number,
		uid: string?
	): boolean
		local pad = PADS[padId]
		if run.phase == "done" or run.breeze[player] == nil or not pad then
			return false
		end
		return seat(player, towerId, pad.x, pad.z, level, bonus, uid, padId)
	end

	-- Place anywhere (#1893): the spot snaps to the grid and must clear the map's path
	-- channel, blocked ground and the towers already down.
	function api.placeAt(
		player: Player,
		towerId: string,
		x: number,
		z: number,
		level: number,
		bonus: number,
		uid: string?
	): boolean
		if run.phase == "done" or run.breeze[player] == nil then
			return false
		end
		local sx, sz = DefenceMaps.snap(x), DefenceMaps.snap(z)
		return DefenceMaps.canPlace(map, sx, sz, spots())
			and seat(player, towerId, sx, sz, level, bonus, uid)
	end

	-- The tower's species table with its fork applied (what range, kind and hits read).
	local function spec(tower: any): any
		return DefenceForks.tower(Defence.TOWERS[tower.towerId], tower.towerId, tower.fork)
	end

	local function owned(player: Player, seq: number): any?
		local tower = run.towers[seq]
		return if run.phase ~= "done" and tower and tower.owner == player then tower else nil
	end

	-- The fork pick at level 3 (D1): once a tower, if the player's Warden level opens forks.
	function api.fork(player: Player, seq: number, fork: string, warden: number): boolean
		local tower = owned(player, seq)
		local species = tower and DefenceForks.FORKS[tower.towerId]
		if
			not (
				tower
				and species
				and species[fork]
				and DefenceForks.open(tower.level, tower.fork, warden)
			)
		then
			return false
		end
		(tower :: any).fork = fork
		return true
	end

	-- The targeting chip: First -> Strongest -> Closest -> First.
	function api.mode(player: Player, seq: number): boolean
		local tower = owned(player, seq)
		if tower then
			tower.mode = DefenceForks.nextMode(tower.mode)
		end
		return tower ~= nil
	end

	-- Sell: the pad frees and 70% of what went into the tower comes back.
	function api.sell(player: Player, seq: number): boolean
		local tower = owned(player, seq)
		if not tower or run.step then -- the guided run keeps its towers
			return false
		end
		run.towers[seq] = nil
		run.breeze[player] += DefenceForks.refund(tower.spent)
		return true
	end

	function api.upgrade(player: Player, seq: number): boolean
		local tower = run.towers[seq]
		if run.phase == "done" or not tower or tower.owner ~= player then
			return false
		end
		local cost = Defence.upgradeCost(tower.towerId, tower.level)
		if cost > (run.breeze[player] or 0) then
			return false
		end
		run.breeze[player] -= cost
		tower.level += 1
		tower.spent += cost
		return true
	end

	-- The early-call intent: skip the rest of the build break for a Breeze bonus.
	function api.nextWave(player: Player): boolean
		if run.phase ~= "build" or run.breeze[player] == nil or run.step == "place" then
			return false
		end
		run.step = if run.step then "watch" else nil
		run.breeze[player] += Defence.NEXT_WAVE_BONUS
		api.startWave()
		return true
	end

	-- Downed: pool the body, then spawn its splitlings where it fell.
	function api.kill(id: number)
		local enemy = run.enemies[id]
		run.enemies[id] = nil
		if deps.killed then
			deps.killed(id, enemy.typeId)
		end
		for _ = 1, enemy.splits do
			api.spawn("mite", enemy.d, true, enemy.route)
		end
	end

	function api.tick(dt: number)
		if run.phase == "done" then
			return
		end
		run.t += dt
		if run.phase == "build" then
			run.buyLeft -= dt
			if run.step == "buy" and run.buyLeft <= 0 then
				run.step = "go"
			end
			run.buildLeft -= if run.step and run.cleared < 2 then 0 else dt -- waves 1-2 wait
			if run.buildLeft <= 0 then
				run.step = if run.step then "watch" else nil
				api.startWave()
			end
			return
		end

		run.spawnIn -= dt
		if #run.queue > 0 and run.spawnIn <= 0 then
			api.spawn(table.remove(run.queue, 1) :: string)
			run.spawnIn = DefenceRun.SPAWN_GAP
		end

		-- Medics top up neighbours; everyone marches (slowed drones at reduced pace).
		local dead = {}
		for _, enemy in run.enemies do
			if enemy.heal then
				for _, other in run.enemies do
					if other.hp < other.maxHp and apart(other, enemy) <= enemy.healRadius then
						other.hp = math.min(other.maxHp, other.hp + enemy.heal * other.maxHp * dt)
					end
				end
			end
			local pace = enemy.speed * (if enemy.slowUntil > run.t then 1 - enemy.slow else 1)
			enemy.d += pace * dt
			locate(enemy, map)
			if enemy.d >= length[enemy.route] then
				run.lives -= if enemy.boss then DefenceRun.LEAK_BOSS else 1
				run.lives = if run.step then math.max(1, run.lives) else run.lives
				if deps.leaked then
					deps.leaked(enemy.id, enemy.typeId)
				end
				dead[enemy.id] = true
			end
		end
		for id in dead do
			run.enemies[id] = nil
		end
		if run.lives <= 0 then -- run over: pay the hold by waves beaten
			run.phase = "done"
			local reward = Defence.reward(run.cleared)
			for player in run.breeze do
				if deps.pay then
					deps.pay(player, reward.breeze)
				end
				if reward.title and deps.title then
					deps.title(player)
				end
			end
			return
		end

		-- Tower volleys: each ready tower strikes a drone it can see in range (ground towers
		-- never lock onto gliders), picked by its targeting mode.
		for _, tower in run.towers do
			tower.cd -= dt
			if tower.cd > 0 then
				continue
			end
			-- Cadence scales with the pace: on the retuned map a drone crosses a reach
			-- window ~speedScale times faster, so a flat 1 s volley can phase-miss the
			-- whole window. Dividing keeps v1's strikes-per-crossing (#1893 tuning).
			tower.cd = DefenceRun.VOLLEY / speedScale
			local stats, pack = spec(tower), {}
			-- High ground: a ledge tower's reach grows (DefenceMaps.rangeBonus) — cloned so
			-- the shared species table never mutates, and hits sees the bonused range.
			local reach: any = table.clone(stats)
			reach.range *= DefenceMaps.rangeBonus(tower.h or 0)
			for _, enemy in run.enemies do
				-- a covered drone is untargetable: the hill's bulk hides it until it clears
				local off = apart(enemy, tower)
				if not enemy.tunnel and off <= reach.range then
					enemy.dist = off -- Defence.hits reads dist/fromTarget on the drone itself
					table.insert(pack, enemy)
				end
			end
			local target = DefenceForks.pick(tower.mode, pack, function(enemy)
				return stats.air or not enemy.flying
			end, left)
			if not target then
				continue
			end
			for _, enemy in pack do
				enemy.fromTarget = apart(enemy, target)
			end
			local scale = Defence.towerDps(tower.towerId, tower.level, tower.bonus)
				/ Defence.TOWERS[tower.towerId].dps
			for _, strike in Defence.hits(reach, target, pack) do
				local enemy = strike.enemy
				if strike.slow then
					enemy.slow, enemy.slowUntil = strike.slow[1], run.t + strike.slow[2]
				end
				if Defence.apply(enemy, strike.damage * scale) > 0 and enemy.hp <= 0 then
					dead[enemy.id] = true
					run.breeze[tower.owner] += if enemy.boss
						then DefenceRun.BOUNTY_BOSS
						else DefenceRun.BOUNTY
				end
			end
		end
		for id in dead do
			if run.enemies[id] then
				api.kill(id)
			end
		end

		if #run.queue == 0 and next(run.enemies) == nil then -- wave beaten: break, then endless
			if Defence.reward(run.wave).ticket then
				for player in run.breeze do
					if deps.ticket then
						deps.ticket(player)
					end
				end
			end
			run.cleared = run.wave
			run.phase = "build"
			run.buildLeft = Defence.BUILD_BREAK
			if run.step and run.cleared >= #Defence.TUTORIAL.waves then -- guided run over
				run.phase, run.step = "done", "done"
				for player in run.breeze do
					if deps.pay then
						deps.pay(player, Defence.reward(run.cleared).breeze)
					end
					if deps.finished then
						deps.finished(player)
					end
				end
			elseif run.step then -- after wave 1, "buy" then GO; after wave 2 the break runs
				run.step, run.buyLeft =
					if run.cleared == 1 then "buy" else "go", Defence.TUTORIAL.buyFor
			end
		end
	end

	-- The sync snapshot the client draws: no handles, just values.
	function api.state()
		local enemies, towers = {}, {}
		for _, e in run.enemies do
			table.insert(enemies, {
				id = e.id,
				typeId = e.typeId,
				route = e.route,
				d = e.d,
				hp = e.hp,
				maxHp = e.maxHp,
				boss = e.boss,
				flying = e.flying,
				tunnel = e.tunnel, -- under a covered stretch (the client draws it dim)
			})
		end
		for seq, tw in run.towers do
			table.insert(towers, {
				seq = seq,
				towerId = tw.towerId,
				level = tw.level,
				pad = tw.pad,
				x = tw.x,
				z = tw.z,
				h = tw.h,
				owner = tw.owner,
				uid = tw.uid,
				mode = tw.mode,
				fork = tw.fork,
				spent = tw.spent,
			})
		end
		return {
			phase = run.phase,
			wave = run.wave,
			cleared = run.cleared,
			lives = run.lives,
			left = math.max(0, run.buildLeft),
			breeze = DefenceKeys.encode(run.breeze), -- by UserId: Instance keys don't cross the wire
			step = run.step,
			modifier = run.modifier,
			enemies = enemies,
			towers = towers,
		}
	end

	local players = deps.players
	if players then
		for _, player in players() do
			api.join(player)
		end
	end
	return api, run
end

return DefenceRun
