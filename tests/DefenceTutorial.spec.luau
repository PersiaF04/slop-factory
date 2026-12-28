-- Critter Defence guided first run (#1611): place -> watch -> buy -> go -> watch -> done, scripted
-- scout waves, lives never below 1, and the normal reward plus `finished` on wave 3's clear.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")

local ana, bo = { Name = "ana" }, { Name = "bo" }

local function make()
	local calls = { pay = {}, finished = 0 }
	local api, run = DefenceRun.new({
		tutorial = true,
		pay = function(_, amount)
			table.insert(calls.pay, amount)
		end,
		finished = function(player)
			calls.finished += if player == ana then 1 else 100
		end,
	})
	api.join(ana)
	return api, run, calls
end

-- Ticks until the wave in flight is beaten (every drone downed or leaked).
local function clear(api: any, run: any)
	for _ = 1, 2000 do
		api.tick(0.25)
		if run.phase ~= "wave" then
			return
		end
	end
end

return function(t)
	t.test("solo: nothing marches until the first critter is placed", function()
		local api, run = make()
		api.join(bo)
		t.expect(run.breeze[bo] == nil and api.state().step == "place", "solo, placing")
		for _ = 1, 200 do
			api.tick(0.25)
		end
		t.expect(run.phase == "build" and run.wave == 0, "the break never runs out")
		t.expect(not api.nextWave(ana), "GO is dark until a critter is down")
		t.expect(
			api.place(ana, "leaf_glider", Defence.TUTORIAL.pad, 1, 0, "u1") and run.step == "watch",
			"placed"
		)
		t.expect(run.phase == "wave" and #run.queue == 3, "wave 1: three scouts")
		api.tick(0.25)
		for _, e in run.enemies do
			-- the cap is in v1 pace; the map's length ratio retunes it like every drone
			t.expect(
				e.typeId == "scout" and e.speed <= Defence.TUTORIAL.speed * run.speedScale,
				"slow scouts"
			)
		end
	end)

	t.test("wave 1 cleared: buy, then GO starts wave 2 for the bonus", function()
		local api, run = make()
		api.place(ana, "leaf_glider", Defence.TUTORIAL.pad, 1, 0, "u1")
		clear(api, run)
		t.expect(run.step == "buy" and run.cleared == 1, "buy after wave 1")
		api.place(ana, "puff_sprite", Defence.TUTORIAL.pad + 1, 1, 0, "u2")
		t.expect(run.step == "go", "a second critter lights GO")
		for _ = 1, 200 do
			api.tick(0.25)
		end
		t.expect(run.phase == "build" and run.wave == 1, "wave 2 waits for GO")
		local before = run.breeze[ana]
		t.expect(api.nextWave(ana) and run.step == "watch" and run.wave == 2, "GO")
		t.expect(run.breeze[ana] == before + Defence.NEXT_WAVE_BONUS, "early-call bonus")
	end)

	t.test("buy times out to go so no tutorial waits on a purchase", function()
		local api, run = make()
		api.place(ana, "leaf_glider", Defence.TUTORIAL.pad, 1, 0, "u1")
		clear(api, run)
		for _ = 1, Defence.TUTORIAL.buyFor * 4 + 1 do
			api.tick(0.25)
		end
		t.expect(run.step == "go" and run.wave == 1, "GO lit, still waiting")
	end)

	t.test("leaks never drop lives below 1; wave 3 is six scouts, then done", function()
		local api, run, calls = make()
		api.place(ana, "gale_moth", 1, 1, 0, "u1")
		run.towers, run.lives = {}, 2 -- no defence: every scout reaches the Anchor
		for wave = 1, 3 do
			clear(api, run)
			t.expect(run.lives == 1 and run.cleared == wave, `wave {wave}: held at 1 life`)
			if wave < 3 then
				api.nextWave(ana)
				t.expect(wave < 2 or #run.queue == 6, "wave 3: six scouts")
			end
		end
		t.expect(run.phase == "done" and api.state().step == "done", "guided run over")
		t.expect(calls.finished == 1, "finished once, for its player")
		t.expect(#calls.pay == 1 and calls.pay[1] == Defence.reward(3).breeze, "normal reward")
	end)

	t.test("a normal run has no step and keeps its own waves", function()
		local api, run = DefenceRun.new({})
		api.join(ana)
		t.expect(api.state().step == nil, "no step")
		api.nextWave(ana)
		t.expect(#run.queue == 4, "wave 1 is Defence.WAVES[1]")
	end)

	t.test("every hint is at most 8 words", function()
		for _, key in { "place", "watch", "buy", "go" } do
			local text = Defence.TEXT.tutorial[key]
			local _, words = string.gsub(text, "%S+", "")
			t.expect(words <= 8, key)
		end
	end)
end
