-- The prize wheel's feel (#1182): the needle rests on the server's wedge, eases out so pegs
-- click slower and slower, rebounds without leaving the wedge.
local Roulette = require("../templates/simulator/src/shared/Roulette")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("the needle rests on the server's wedge after full turns, from anywhere", function()
		for _, n in { 6, 8, 12 } do
			for index = 1, n do
				for _, from in { 0, 37, -90, 1234.5 } do
					for _, jitter in { -1, 0, 0.6, 1, 4 } do
						local to = Roulette.target(from, index, n, jitter)
						t.expect(Roulette.wedge(to, n) == index, `{n}:{index} from {from}`)
						t.expect(to - from >= Roulette.TURNS * 360, "spins at least TURNS")
						t.expect(to - from < (Roulette.TURNS + 1) * 360, "and under a turn more")
					end
				end
			end
		end
	end)

	t.test("eases out, rides past and settles home without leaving the wedge", function()
		local n, from = 8, 15
		local to, over = Roulette.target(from, 3, n, 1), Roulette.over(n)
		t.expect(
			Roulette.angle(from, to, 0, over) == from and Roulette.angle(from, to, 1, over) == to
		)
		local run = 1 - Roulette.SETTLE
		t.expect(math.abs(Roulette.angle(from, to, run, over) - (to + over)) < 1e-9, "rides over")
		local last, step = -math.huge, 1 / 400
		for k = 0, math.floor(run / step) do
			local a = Roulette.angle(from, to, k * step, over)
			t.expect(a >= last, "never runs backwards before the rebound")
			last = a
		end
		for k = 0, 20 do
			local a = Roulette.angle(from, to, run + Roulette.SETTLE * k / 20, over)
			t.expect(Roulette.wedge(a, n) == 3, `rebound stays in the wedge at {k}`)
		end
	end)

	t.test("pegs click fast at the start and slow at the end", function()
		local n, from = 8, 0
		local to, over = Roulette.target(from, 5, n, 0), Roulette.over(n)
		local function pegsIn(a: number, b: number): number
			local pa = Roulette.peg(Roulette.angle(from, to, a, over), n)
			return Roulette.peg(Roulette.angle(from, to, b, over), n) - pa
		end
		t.expect(pegsIn(0, 0.1) > 4 * pegsIn(0.7, 0.8), "the click rate falls off")
		t.expect(Roulette.audible(1, nil) and not Roulette.audible(1.01, 1), "click throttle")
		t.expect(Roulette.audible(1 + Roulette.MIN_TICK * 1.01, 1), "clicks again after MIN_TICK")
	end)

	t.test("a peg knocks the needle back and lets go", function()
		t.expect(Roulette.flick(0) == -Roulette.FLICK, "full knock on the hit")
		t.expect(Roulette.flick(Roulette.FLICK_TIME / 2) > -Roulette.FLICK, "decays")
		t.expect(Roulette.flick(Roulette.FLICK_TIME) == 0 and Roulette.flick(-1) == 0, "rests")
	end)

	t.test("the rim chases, runs, flashes, and holds still under reduced motion", function()
		local function count(beat: number, mode): number
			local on = 0
			for i = 1, Roulette.BULBS do
				on += if Roulette.lit(i, beat, mode) then 1 else 0
			end
			return on
		end
		t.expect(count(0, "idle") == Roulette.BULBS / 4, "a quarter lit at idle")
		t.expect(Roulette.lit(4, 0, "idle") and Roulette.lit(3, 1, "idle"), "it moves along")
		t.expect(count(0, "spin") > count(0, "idle"), "busier while spinning")
		t.expect(count(0, "win") == Roulette.BULBS and count(2, "win") < Roulette.BULBS, "flash")
		t.expect(count(0, "still") == count(7, "still") and count(0, "still") > 0, "still")
	end)

	t.test("wedges use the tokens, neighbours differ, the jackpot is gold and reads", function()
		for _, n in { 6, 8 } do
			local hues = Roulette.colours(Theme.base, n)
			t.expect(#hues == n and hues[n] == Theme.base.premium, "jackpot gold")
			for i = 1, n do
				t.expect(hues[i] ~= hues[i % n + 1], `{n}: wedges {i} and its neighbour differ`)
				local ink = Theme.contrast(Theme.base.ink, hues[i])
				t.expect(
					math.max(ink, Theme.contrast(Theme.base.chalk, hues[i])) >= 4.5,
					`{i} reads`
				)
			end
		end
	end)

	t.test("the free-spin timer fills from the server's SpinLeft and never invents one", function()
		local fill, peak = Roulette.progress(300, nil)
		t.expect(fill == 0 and peak == 300, "starts empty")
		fill, peak = Roulette.progress(75, peak)
		t.expect(fill == 0.75 and peak == 300, "fills")
		fill, peak = Roulette.progress(0, peak)
		t.expect(fill == 1 and peak == nil, "full when ready, peak reset")
		t.expect(Roulette.progress(nil, 300) == nil and Roulette.progress(-1, 300) == nil, "spent")
	end)
end
