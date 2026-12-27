-- Critter Defence run (#1611 Part 2a): the march, leaks, lives and the wave cycle.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local ana = { Name = "ana" }

local function make()
	local calls = { leaked = 0 }
	local api, run = DefenceRun.new({
		leaked = function()
			calls.leaked += 1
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
	t.test("zero lives ends the run", function()
		local api, run = make()
		api.join(ana)
		run.phase, run.wave, run.queue, run.lives = "wave", 31, { "runner" }, 1
		runUntil(api, run, "done")
		t.expect(run.phase == "done", "run over")
	end)
end
