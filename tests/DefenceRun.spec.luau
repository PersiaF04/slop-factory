-- Critter Defence run (#1611): the march along the routes, leaks, lives and the wave cycle.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceLayout = require("../templates/simulator/src/shared/DefenceLayout")
local DefenceMaps = require("../templates/simulator/src/shared/DefenceMaps")
local M, MAP = DefenceMaps, DefenceMaps.MAPS.meadow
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
		api.spawn("medic", 30, false, "main") -- ahead on the same leg: the runner closes in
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
		run.enemies[api.spawn("runner")].d = 1e9 -- leak it now
		api.tick(0.2)
		t.expect(run.phase == "build" and calls.ticket == 1, "ticket on the milestone clear")
	end)
	t.test(
		"placements and upgrades spend in-run Breeze; no pad, taken and unknown reject",
		function()
			local api, run = make()
			api.join(ana)
			t.expect(api.place(ana, "gale_moth", 4, 1, 0), "first placement")
			t.expect(run.breeze[ana] == Defence.BREEZE_START - 40, "40 spent")
			t.expect(
				run.towers[1].x == M.snap(-40) and run.towers[1].z == M.snap(-42),
				"on pad 4's snapped studs"
			)
			t.expect(not api.place(ana, "leaf_glider", 0, 1, 0), "no pad 0")
			t.expect(not api.place(ana, "leaf_glider", 13, 1, 0), "no pad 13")
			t.expect(not api.place(ana, "leaf_glider", 4, 1, 0), "one tower a spot")
			t.expect(not api.place(ana, "nope", 5, 1, 0), "unknown species rejected")
			t.expect(api.place(ana, "leaf_glider", 5, 1, 0, "uid-1"), "second species placed")
			t.expect(not api.place(ana, "thunder_ray", 6, 1, 0, "uid-1"), "one critter, one spot")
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
		t.expect(
			api.place(ana, "puff_sprite", { x = -40, z = -80 }, 1, 9),
			"puff sprite placed beside the return leg"
		)
		local placed = run.breeze[ana]
		run.phase, run.wave = "wave", 9
		api.spawn("mite", 460)
		api.spawn("glider", 460, false, "main") -- sails past the same spot, unseen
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
		local early = routes(MAP.branchFrom - 1)
		t.expect(table.concat(early, ",") == "main,main,main,main", "all main before it")
		local late = routes(MAP.branchFrom)
		t.expect(table.concat(late, ",") == "main,branch,main,branch", table.concat(late, ","))
	end)
	t.test("a branch drone leaks at the branch's end; its splitlings keep its route", function()
		local api, run, calls = make()
		run.phase, run.wave = "wave", MAP.branchFrom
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
		local scout = run.enemies[api.spawn("scout", M.length(MAP, "branch") - 0.1)]
		t.expect(scout.route == "main", "third spawn back on main")
		scout.route = "branch"
		api.tick(0.2)
		t.expect(calls.leaked == 1 and run.lives == Defence.SHARED_LIVES - 1, "leaked early")
	end)
	t.test("towers measure board studs, reaching the branch's west drop", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(
			api.place(ana, "leaf_glider", { x = -140, z = -40 }, 1, 0),
			"east of the branch leg"
		)
		run.phase, run.wave = "wave", MAP.branchFrom
		api.spawn("plated", 200)
		local id = api.spawn("plated", 70) -- branch: 10 studs west of the tower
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
			st.towers[1].x == -20 and st.towers[1].z == -40 and st.towers[1].h == 12,
			"board studs and the hill's height in the snapshot"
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
		t.expect(api.place(ana, "gale_moth", 4, 2, 0), "a level 2 moth")
		t.expect(not api.fork(ana, 1, "needle", 5), "no fork before level 3")
		t.expect(api.upgrade(ana, 1), "to level 3")
		t.expect(not api.fork(ana, 1, "needle", 1), "Warden 1 keeps forks shut")
		t.expect(not api.fork(ana, 1, "storm", 5), "another species' fork")
		t.expect(api.fork(ana, 1, "needle", 2) and run.towers[1].fork == "needle", "forked")
		t.expect(not api.fork(ana, 1, "cyclone", 5), "once a tower")
		t.expect(api.mode(ana, 1) and run.towers[1].mode == "strongest", "the chip cycles")
		t.expect(not api.mode({ Name = "bo" }, 1), "not theirs")
		local before = run.breeze[ana]
		t.expect(api.sell(ana, 1) and run.towers[1] == nil, "sold, spot free")
		t.expect(run.breeze[ana] == before + math.floor((40 + 90) * 0.7), "70% of place + upgrade")
		t.expect(api.place(ana, "leaf_glider", 4, 1, 0), "the spot takes a new tower")
	end)
	t.test("a Strongest tower aims at the toughest drone in range, not the front one", function()
		local api, run = make()
		api.join(ana)
		t.expect(
			api.place(ana, "leaf_glider", { x = -40, z = -80 }, 1, 0) and api.mode(ana, 1),
			"a Strongest glider"
		)
		local tw, near = run.towers[1], {} -- two spots on the main route within its reach
		for d = 0, M.length(MAP, "main"), 1 do
			local x, z = M.at(MAP, "main", d)
			if math.sqrt((x - tw.x) ^ 2 + (z - tw.z) ^ 2) < 20 then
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
	t.test("towers place anywhere the map clears; the old pads resolve as fallback", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(
			api.place(ana, "leaf_glider", { x = -40.9, z = -89.7 }, 1, 0),
			"free grass, snapped"
		)
		t.expect(
			run.towers[1].x == -40 and run.towers[1].z == -88 and run.towers[1].h == 6,
			"on the grid, standing on the low ledge"
		)
		t.expect(not api.place(ana, "leaf_glider", { x = 0, z = -108 }), "on the first leg")
		t.expect(not api.place(ana, "leaf_glider", { x = 70, z = 80 }), "in the ravine")
		t.expect(not api.place(ana, "leaf_glider", { x = 158, z = 0 }), "off the board")
		t.expect(not api.place(ana, "leaf_glider", { x = -36, z = -88 }), "on another tower")
		t.expect(not api.place(ana, "leaf_glider", "nope"), "a bad spot rejects")
		t.expect(not api.place(ana, "leaf_glider", 1, 1, 0), "pad 1 now sits on the route")
		t.expect(api.place(ana, "leaf_glider", 8, 1, 0), "pad 8 still clears the board")
		t.expect(run.towers[2].pad == 8 and run.towers[2].x == -64, "pad fallback stored")
	end)
	t.test("a ledge tower's high ground lifts its range", function()
		local api, run = make()
		api.join(ana)
		run.breeze[ana] = 1e9
		t.expect(api.place(ana, "leaf_glider", { x = -16, z = -8 }, 1, 0), "on the hill")
		t.expect(run.towers[1].h == 12, "hill height stored")
		run.phase, run.wave = "wave", 1
		-- The drone walks the z = -10 leg under the hill: about 31 studs out, past the
		-- species' 28-stud range — only the ledge's 1.2x lift reaches it.
		local id = api.spawn("mite", 738)
		api.tick(0.2)
		t.expect(run.enemies[id] == nil, "downed from the ledge")
	end)
	t.test("drones keep their time-to-Anchor on the bigger board", function()
		local api, run = make()
		local main = M.length(MAP, "main")
		for typeId, type_ in Defence.ENEMIES do
			local tta = main / (type_.speed * run.pace)
			t.expect(tta >= 25 and tta <= 100, `{typeId} crosses in {tta}s`)
			local was = DefenceLayout.length("main") / type_.speed
			t.expect(math.abs(tta - was) / was < 0.05, `{typeId} keeps its old pressure`)
		end
		run.phase, run.wave = "wave", 1
		local id = api.spawn("scout")
		t.expect(run.enemies[id].speed == Defence.ENEMIES.scout.speed * run.pace, "scaled")
	end)
end
