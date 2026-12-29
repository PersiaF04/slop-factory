-- Critter Defence run (#1611): the march along the routes, leaks, lives and the wave cycle.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceLayout = require("../templates/simulator/src/shared/DefenceLayout")
local DefenceMaps = require("../templates/simulator/src/shared/DefenceMaps")
local L = DefenceLayout
local Maps = DefenceMaps
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local ana = { Name = "ana" }

local function make()
	local calls = { pay = {}, ticket = 0, title = 0, leaked = 0, spawned = {}, killed = {} }
	local api, run = DefenceRun.new({
		pay = function(_, amount)
			table.insert(calls.pay, amount)
		end,
		ticket = function()
			calls.ticket += 1
		end,
		title = function()
			calls.title += 1
		end,
		leaked = function()
			calls.leaked += 1
		end,
		spawned = function(_, typeId)
			calls.spawned[typeId] = (calls.spawned[typeId] or 0) + 1
		end,
		killed = function(_, typeId)
			calls.killed[typeId] = (calls.killed[typeId] or 0) + 1
		end,
	})
	return api, run, calls
end

local function runUntil(api: any, run: any, phase: string)
	for _ = 1, 3000 do -- 10 minutes: a slow drone's whole walk of the main route
		api.tick(0.2)
		if run.phase == phase then
			return
		end
	end
end

return function(t)
	t.test("players join with starter Breeze; the build break ends and drones march", function()
		local api, run = make()
		api.join(ana)
		t.expect(run.breeze[ana] == Defence.BREEZE_START, "starter Breeze")
		run.buildLeft = 0.1
		api.tick(0.2)
		t.expect(run.phase == "wave" and run.wave == 1, "wave 1 starts")
		for _ = 1, 40 do
			api.tick(0.2)
		end
		for _, e in run.enemies do
			t.expect(e.d > 0, "drones marching down the seam")
		end
	end)
	t.test("unstopped drones drain the shared lives at the anchor", function()
		local api, run, calls = make()
		run.phase, run.wave, run.queue = "wave", 1, { "runner" }
		runUntil(api, run, "build")
		t.expect(calls.leaked == 1 and run.lives == Defence.SHARED_LIVES - 1, "one leak, one life")
		t.expect(run.cleared == 1 and run.wave == 1, "the march ended, wave counted")
	end)
	t.test("a downed drone pools its body and splitlings don't resplit", function()
		local api, run, calls = make()
		run.phase, run.wave = "wave", 6
		local id = api.spawn("mite")
		api.kill(id)
		t.expect(calls.killed.mite == 1 and calls.spawned.mite == 3, "one down, two splitlings")
		local splits = {}
		for eid, e in run.enemies do
			splits[eid] = e.splits
		end
		for eid, n in splits do
			t.expect(eid ~= id and n == 0, "splitlings carry no further splits")
		end
	end)
	t.test("a medic tops up neighbours; a slowed drone marches at reduced pace", function()
		local api, run = make()
		run.phase, run.wave = "wave", 12
		local hurt = api.spawn("runner")
		run.enemies[hurt].hp = 1
		-- the meadow's branch leaves the start at once: the medic walks the runner's leg,
		-- seeded ahead so the quicker runner passes through its 4-stud healing reach
		api.spawn("medic", 12, nil, "main")
		for _ = 1, 10 do
			api.tick(0.2)
		end
		t.expect(run.enemies[hurt].hp > 1, "medic healed the runner")
		run.enemies[hurt].slow, run.enemies[hurt].slowUntil = 0.5, run.t + 10
		local before = run.enemies[hurt].d
		api.tick(0.2)
		local step = run.enemies[hurt].d - before
		t.expect(step < run.enemies[hurt].speed * 0.2 * 0.75, "slowed below the full pace")
	end)
	t.test("a milestone wave pays its egg ticket on the clear", function()
		local api, run, calls = make()
		api.join(ana)
		run.phase, run.wave = "wave", 10
		run.enemies[api.spawn("runner")].d = Maps.length(run.map, "main") -- leak it now
		api.tick(0.2)
		t.expect(run.phase == "build" and calls.ticket == 1, "ticket on the milestone clear")
	end)
	t.test(
		"placements and upgrades spend in-run Breeze; no pad, taken and unknown reject",
		function()
			local api, run = make()
			api.join(ana)
			t.expect(api.place(ana, "gale_moth", 1, 1, 0), "first placement")
			t.expect(run.breeze[ana] == Defence.BREEZE_START - 40, "40 spent")
			t.expect(run.towers[1].x == L.PADS[1].x and run.towers[1].z == L.PADS[1].z, "on pad 1")
			t.expect(not api.place(ana, "leaf_glider", 0, 1, 0), "no pad 0")
			t.expect(not api.place(ana, "leaf_glider", 13, 1, 0), "no pad 13")
			t.expect(not api.place(ana, "leaf_glider", 1, 1, 0), "one tower a pad")
			t.expect(not api.place(ana, "nope", 2, 1, 0), "unknown species rejected")
			t.expect(api.place(ana, "leaf_glider", 2, 1, 0, "uid-1"), "second species placed")
			t.expect(not api.place(ana, "thunder_ray", 3, 1, 0, "uid-1"), "one critter, one pad")
			t.expect(not api.upgrade(ana, 99), "not theirs")
			run.breeze[ana] = 200
			t.expect(api.upgrade(ana, 1), "upgrade one")
			t.expect(run.towers[1].level == 2 and run.breeze[ana] == 200 - 60)
		end
	)
	t.test("the early call pays its bonus and starts the wave now", function()
		local api, run = make()
		api.join(ana)
		t.expect(api.nextWave(ana), "early call accepted")
		t.expect(
			run.phase == "wave"
				and run.breeze[ana] == Defence.BREEZE_START + Defence.NEXT_WAVE_BONUS,
			"bonus paid, wave running"
		)
		t.expect(not api.nextWave(ana), "no early call mid-wave")
	end)
	t.test("towers strike the front drone, pay bounty and miss gliders without air", function()
		local api, run, calls = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(api.place(ana, "puff_sprite", 1, 1, 9), "puff sprite placed by the straight")
		local placed = run.breeze[ana]
		run.phase, run.wave = "wave", 9
		api.spawn("mite")
		api.spawn("glider")
		for _ = 1, 80 do -- 16 s: the mite is downed and splits; the glider sails on untouched
			api.tick(0.2)
		end
		t.expect(calls.spawned.mite == 3, "the downed mite's splits spawned two more")
		t.expect(not calls.killed.glider, "puff sprite never hit the glider")
		t.expect(run.breeze[ana] > placed, "bounty paid to the tower's owner")
	end)
	t.test("from the branch wave every other spawn takes the branch", function()
		local api, run = make()
		local function routes(wave: number): { string }
			run.wave = wave - 1
			api.startWave()
			local out = {}
			for i = 1, 4 do
				out[i] = run.enemies[api.spawn(table.remove(run.queue, 1) :: string)].route
			end
			run.enemies = {}
			return out
		end
		local early = routes(run.map.branchFrom - 1)
		t.expect(table.concat(early, ",") == "main,main,main,main", "all main before it")
		local late = routes(run.map.branchFrom)
		t.expect(table.concat(late, ",") == "main,branch,main,branch", table.concat(late, ","))
	end)
	t.test("a branch drone leaks at the branch's end; its splitlings keep its route", function()
		local api, run, calls = make()
		run.phase, run.wave = "wave", run.map.branchFrom
		api.spawn("scout")
		local id = api.spawn("mite")
		local mite = run.enemies[id]
		t.expect(mite.route == "branch", "second spawn on the branch")
		mite.d = 40
		api.kill(id)
		for _, e in run.enemies do
			if e.typeId == "mite" then
				t.expect(e.route == "branch" and e.d == 40, "splitling where the mite fell")
			end
		end
		run.enemies = {}
		local scout = run.enemies[api.spawn("scout", Maps.length(run.map, "branch") - 0.1)]
		t.expect(scout.route == "main", "third spawn back on main")
		scout.route = "branch"
		api.tick(0.2)
		t.expect(calls.leaked == 1 and run.lives == Defence.SHARED_LIVES - 1, "leaked early")
	end)
	-- On the Meadow board (#1893) the pad between the branch and the west leg is pad 12.
	t.test("towers measure board studs, so pad 12 covers the branch beside the west leg", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(api.place(ana, "leaf_glider", 12, 1, 0), "between the west leg and the branch")
		run.phase, run.wave = "wave", run.map.branchFrom
		api.spawn("plated", 200) -- main: (50, -110) on the long straight, out of reach
		local id = api.spawn("plated", 70) -- branch: at (-150, -40), 12 studs west of pad 12
		local hp = run.enemies[id].hp
		api.tick(0.2)
		t.expect(run.enemies[id].hp < hp, "struck across the board")
	end)
	t.test("state() snapshots the run for DefenceSync", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		api.place(ana, "leaf_glider", 5, 2, 0)
		run.phase, run.wave = "wave", 3
		api.spawn("walker")
		local st = api.state()
		t.expect(st.phase == "wave" and st.wave == 3 and st.lives == Defence.SHARED_LIVES)
		t.expect(st.enemies[1].typeId == "walker" and st.enemies[1].boss, "boss in the snapshot")
		t.expect(st.enemies[1].route == "main", "route in the snapshot")
		t.expect(st.towers[1].towerId == "leaf_glider" and st.towers[1].level == 2)
		t.expect(st.towers[1].pad == 5, "pad in the snapshot")
		t.expect(
			st.towers[1].x == L.PADS[5].x and st.towers[1].z == L.PADS[5].z,
			"board spot in the snapshot"
		)
		t.expect(st.towers[1].h == 0, "flat ground, no ledge height")
	end)
	t.test(
		"placeAt seats a tower on open meadow and refuses path, blocked, towers, edge",
		function()
			local api, run = make()
			api.join(ana)
			run.breeze[ana] = 1e9
			t.expect(api.placeAt(ana, "gale_moth", 88, -40, 1, 0), "open meadow")
			t.expect(
				run.towers[1].x == 88 and run.towers[1].z == -40 and run.towers[1].pad == nil,
				"on its grid cell, no pad"
			)
			t.expect(
				not api.placeAt(ana, "gale_moth", 88.7, -40.3, 1, 0),
				"snapped onto the same cell"
			)
			t.expect(not api.placeAt(ana, "gale_moth", 0, -110, 1, 0), "on the main route")
			t.expect(not api.placeAt(ana, "gale_moth", 60, 80, 1, 0), "in the ravine")
			t.expect(not api.placeAt(ana, "gale_moth", 200, 0, 1, 0), "off the board")
			t.expect(not api.placeAt(ana, "nope", 100, -40, 1, 0), "an unknown species")
			t.expect(api.placeAt(ana, "gale_moth", 100, -40, 1, 0), "another open cell")
		end
	)
	t.test("a ledge tower reaches past its flat range with the high-ground bonus", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		-- the hill's south-west edge stands over the covered leg, so the path rule lifts
		t.expect(api.placeAt(ana, "leaf_glider", -30, -20, 1, 0), "the hill over the tunnel")
		t.expect(run.towers[1].h == 12, "on the hill")
		run.phase, run.wave = "wave", 2
		local id = api.spawn("plated", 670) -- at (-60, -10): 32 studs off, past the flat 28
		run.enemies[id].speed = 0 -- held: the bonus, not the march, is what's tested
		local hp = run.enemies[id].hp
		api.tick(0.2)
		t.expect(run.enemies[id].hp < hp, "the ledge's +20% reached it")
	end)
	t.test("a crossing drone still sees the v1 strikes-per-window (#1893 tuning)", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		-- 16 studs off the second leg's dogleg: the window covers both legs (~59 studs).
		t.expect(api.placeAt(ana, "leaf_glider", 104, -80, 1, 0), "off the dogleg")
		run.phase, run.wave = "wave", 9
		local id = api.spawn("mite", 240) -- ~35 studs/s at the retuned pace
		local drone = run.enemies[id]
		drone.hp, drone.maxHp = 1e9, 1e9 -- tanky: the window, not the kill, is what's tested
		local strikes, hp = 0, drone.hp
		for _ = 1, 200 do
			api.tick(0.1)
			if drone.hp < hp then
				strikes += 1
				hp = drone.hp
			end
			if drone.d > 336 then -- past the window's far edge
				break
			end
		end
		t.expect(strikes >= 3, `the window saw {strikes} volleys, a flat VOLLEY phase-misses`)
	end)
	t.test("a covered drone is untargetable until it leaves the tunnel", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(api.placeAt(ana, "leaf_glider", 52, -4, 1, 0), "by the tunnel mouth")
		run.phase, run.wave = "wave", 2
		local id = api.spawn("plated", 758) -- under the hill's mouth, 25 studs off
		local drone = run.enemies[id]
		drone.speed = 0 -- held in place so the flag, not the march, is what's tested
		local hp = drone.hp
		api.tick(0.2)
		t.expect(drone.hp == hp, "covered: the volley can't see it")
		drone.d = 776 -- out the far side, 12 studs off
		api.tick(1) -- past the volley cooldown
		t.expect(drone.hp < hp, "struck once clear")
	end)
	t.test("a drone under the hill carries its tunnel flag", function()
		local api, run = make()
		run.phase, run.wave = "wave", 2
		local id = api.spawn("scout", 730) -- the covered leg under the hill
		t.expect(run.enemies[id].tunnel, "covered under the hill")
		run.enemies[id].d = 770 -- past the hill, on the open leg
		api.tick(0.01)
		t.expect(not run.enemies[id].tunnel, "clear past it")
	end)
	t.test("spawn speeds retune to the map's length so time-to-Anchor holds", function()
		local api, run = make()
		t.expect(
			math.abs(run.speedScale - Maps.length(run.map, "main") / L.length("main")) < 1e-6,
			"pace scale from the routes' lengths"
		)
		local id = api.spawn("scout")
		t.expect(
			math.abs(run.enemies[id].speed - Defence.ENEMIES.scout.speed * run.speedScale) < 1e-6,
			"scaled pace"
		)
	end)
	t.test("zero lives ends the run and pays by the wave cleared", function()
		local api, run, calls = make()
		api.join(ana)
		run.cleared = 30
		run.phase, run.wave, run.queue, run.lives = "wave", 31, { "runner" }, 1
		runUntil(api, run, "done")
		t.expect(calls.pay[1] == 30 * Defence.REWARD_PER_WAVE, "Breeze by wave held")
		t.expect(calls.title == 1, "the tuned set cleared: title granted")
	end)
	t.test("forks open at level 3 with Warden, modes cycle, and a sale refunds 70%", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 500
		t.expect(api.place(ana, "gale_moth", 1, 2, 0), "a level 2 moth")
		t.expect(not api.fork(ana, 1, "needle", 5), "no fork before level 3")
		t.expect(api.upgrade(ana, 1), "to level 3")
		t.expect(not api.fork(ana, 1, "needle", 1), "Warden 1 keeps forks shut")
		t.expect(not api.fork(ana, 1, "storm", 5), "another species' fork")
		t.expect(api.fork(ana, 1, "needle", 2) and run.towers[1].fork == "needle", "forked")
		t.expect(not api.fork(ana, 1, "cyclone", 5), "once a tower")
		t.expect(api.mode(ana, 1) and run.towers[1].mode == "strongest", "the chip cycles")
		t.expect(not api.mode({ Name = "bo" }, 1), "not theirs")
		local before = run.breeze[ana]
		t.expect(api.sell(ana, 1) and run.towers[1] == nil, "sold, pad free")
		t.expect(run.breeze[ana] == before + math.floor((40 + 90) * 0.7), "70% of place + upgrade")
		t.expect(api.place(ana, "leaf_glider", 1, 1, 0), "the pad takes a new tower")
	end)
	t.test("a Strongest tower aims at the toughest drone in range, not the front one", function()
		local api, run = make()
		api.join(ana)
		t.expect(api.place(ana, "leaf_glider", 1, 1, 0) and api.mode(ana, 1), "a Strongest glider")
		local pad, near = L.PADS[1], {} -- two spots on the main route within the glider's reach
		for d = 0, Maps.length(run.map, "main"), 1 do
			local x, z = Maps.at(run.map, "main", d)
			if math.sqrt((x - pad.x) ^ 2 + (z - pad.z) ^ 2) < 20 then
				table.insert(near, d)
			end
		end
		local function drone(id, hp, d)
			return {
				id = id,
				hp = hp,
				maxHp = hp,
				route = "main",
				d = d,
				speed = 0,
				slow = 0,
				slowUntil = 0,
				splits = 0,
			}
		end
		local front, tough = drone(1, 5, near[#near]), drone(2, 90, near[1]) -- front: further along
		run.enemies = { [1] = front, [2] = tough }
		run.phase = "wave"
		api.tick(0.01)
		t.expect(front.hp == 5 and tough.hp < 90, "the tough one took the volley")
	end)
	t.test("a drone under the hill carries its tunnel flag", function()
		local api, run = make()
		run.phase, run.wave = "wave", 2
		local id = api.spawn("scout", 730) -- the covered leg under the hill
		t.expect(run.enemies[id].tunnel, "covered under the hill")
		run.enemies[id].d = 770 -- past the hill, on the open leg
		api.tick(0.01)
		t.expect(not run.enemies[id].tunnel, "clear past it")
	end)
	t.test("spawn speeds retune to the map's length so time-to-Anchor holds", function()
		local api, run = make()
		t.expect(
			math.abs(run.speedScale - Maps.length(run.map, "main") / L.length("main")) < 1e-6,
			"pace scale from the routes' lengths"
		)
		local id = api.spawn("scout")
		t.expect(
			math.abs(run.enemies[id].speed - Defence.ENEMIES.scout.speed * run.speedScale) < 1e-6,
			"scaled pace"
		)
	end)
	t.test("an unstopped drone reaches the Anchor inside the v1 band", function()
		local api, run, calls = make()
		run.phase, run.wave, run.queue = "wave", 1, { "runner" }
		runUntil(api, run, "build")
		t.expect(calls.leaked == 1, "it walked the whole meadow route")
		local v1 = L.length("main") / Defence.ENEMIES.runner.speed -- ~35 s at the old pace
		t.expect(
			run.t > v1 * 0.9 and run.t < v1 * 1.1,
			`time-to-Anchor held the band: {math.floor(run.t * 10) / 10}s vs {v1}s`
		)
	end)
end
