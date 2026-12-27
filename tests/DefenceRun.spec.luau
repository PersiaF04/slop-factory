-- Critter Defence run (#1611 Part 2a): the march, leaks, lives and the wave cycle.
local Defence = require("../templates/simulator/src/shared/Defence")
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
	for _ = 1, 400 do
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
		api.spawn("medic")
		for _ = 1, 10 do
			api.tick(0.2)
		end
		t.expect(run.enemies[hurt].hp > 1, "medic healed the runner")
		run.enemies[hurt].slow, run.enemies[hurt].slowUntil = 0.5, run.t + 10
		local before = run.enemies[hurt].d
		api.tick(0.2)
		local step = run.enemies[hurt].d - before
		t.expect(step < 2.0 * 0.2 * 0.75, "slowed below the full pace")
	end)
	t.test("a milestone wave pays its egg ticket on the clear", function()
		local api, run, calls = make()
		api.join(ana)
		run.phase, run.wave = "wave", 10
		run.enemies[api.spawn("runner")].d = DefenceRun.PATH -- leak it to end the march fast
		api.tick(0.2)
		t.expect(run.phase == "build" and calls.ticket == 1, "ticket on the milestone clear")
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
end
