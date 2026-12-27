--!strict
-- Critter Defence run (#1611 Part 2a): the server-authoritative wave runner's lifecycle —
-- spawn the wave's march, drones move down the seam, leaks drain shared lives, a cleared
-- wave counts towards the run total, zero lives ends it. Rewards, tower volleys,
-- splits/heals and the in-run economy land in Part 2b; DefenceSync wiring after that.
-- Defence lives in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local Defence = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Defence)
	else require("../shared/Defence")

local DefenceRun = {}

export type Deps = {
	players: (() -> { Player })?,
	pay: ((player: Player, amount: number) -> ())?, -- run-end Breeze through the economy
	ticket: ((player: Player) -> ())?, -- a TICKET_WAVES milestone cleared
	title: ((player: Player) -> ())?, -- the tuned set cleared
	spawned: ((id: number, typeId: string) -> ())?,
	leaked: ((id: number, typeId: string) -> ())?,
	killed: ((id: number, typeId: string) -> ())?,
}

DefenceRun.PATH = 60 -- studs of seam from the mouth to the Kite Anchor (world maps it)
DefenceRun.SPAWN_GAP = 0.8 -- seconds between drone spawns in a wave
DefenceRun.LEAK_BOSS = 5 -- shared lives a walker costs; any other drone costs 1

function DefenceRun.new(deps: Deps)
	local run = {
		phase = "build", -- build | wave | done
		t = 0, -- run clock: slows and heals read it
		wave = 0, -- wave in flight (0 = none started)
		cleared = 0, -- waves beaten: rewards read this
		lives = Defence.SHARED_LIVES,
		buildLeft = Defence.BUILD_BREAK,
		breeze = {}, -- in-run Breeze per player
		towers = {}, -- Part 2b fills it
		enemies = {}, -- { [id]: drone record }
		queue = {}, -- pending spawns, flat list of typeIds
		spawnIn = 0,
		nextId = 1,
	}
	local api = {}

	function api.spawn(typeId: string, dist: number?, noSplits: boolean?)
		local type_ = Defence.ENEMIES[typeId]
		local hp = Defence.enemyHp(math.max(run.wave, 1), typeId)
		local id = run.nextId
		run.nextId += 1
		run.enemies[id] = {
			id = id,
			typeId = typeId,
			hp = hp,
			maxHp = hp,
			shield = type_.shield or 0,
			armour = type_.armour or 0,
			speed = type_.speed,
			flying = type_.flying == true,
			splits = if noSplits then 0 else type_.splits or 0, -- splitlings don't resplit
			heal = type_.heal,
			healRadius = type_.healRadius or 0,
			boss = type_.boss == true,
			d = dist or 0,
			slow = 0,
			slowUntil = -1,
		}
		if deps.spawned then
			deps.spawned(id, typeId)
		end
		return id
	end

	function api.startWave()
		run.wave += 1
		run.phase = "wave"
		run.queue = {}
		for _, pair in Defence.spawnList(run.wave) do
			for _ = 1, pair[2] do
				table.insert(run.queue, pair[1])
			end
		end
		run.spawnIn = 0
	end

	function api.join(player: Player)
		if run.breeze[player] == nil then
			run.breeze[player] = Defence.BREEZE_START
		end
	end

	function api.leave(player: Player)
		run.breeze[player] = nil
	end

	-- Downed: pool the body, then spawn its splitlings where it fell.
	function api.kill(id: number)
		local enemy = run.enemies[id]
		run.enemies[id] = nil
		if deps.killed then
			deps.killed(id, enemy.typeId)
		end
		for _ = 1, enemy.splits do
			api.spawn("mite", enemy.d, true)
		end
	end

	function api.tick(dt: number)
		if run.phase == "done" then
			return
		end
		run.t += dt
		if run.phase == "build" then
			run.buildLeft -= dt
			if run.buildLeft <= 0 then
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
					if
						other.hp < other.maxHp
						and math.abs(other.d - enemy.d) <= enemy.healRadius
					then
						other.hp = math.min(other.maxHp, other.hp + enemy.heal * other.maxHp * dt)
					end
				end
			end
			local pace = enemy.speed * (if enemy.slowUntil > run.t then 1 - enemy.slow else 1)
			enemy.d += pace * dt
			if enemy.d >= DefenceRun.PATH then
				run.lives -= if enemy.boss then DefenceRun.LEAK_BOSS else 1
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
		end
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
