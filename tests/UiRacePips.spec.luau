-- UiRacePips (#1853 R3, relayout #1862): CHECKPOINTS 7 px dots in the strip row —
-- `set` fills the ones passed accent, marks the next, and `step` pulses it.
local roblox = require("@lune/roblox")
local FakeUi = require("./FakeUi")
local RacePips = require("../templates/simulator/src/client/ui/RacePips")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("CHECKPOINTS 7 px dots, filled accent by set(filled)", function()
		local rbx, made = FakeUi.world()
		local pips = RacePips.build(rbx, Theme, RaceTrack, {})
		local count = 0
		for _, n in made do
			if string.find(n.Name, "^Pip%d+$") then
				count += 1
				t.expect(n.Size.X.Offset == RacePips.DOT, "7 px dots per the strip layout")
			end
		end
		t.expect(count == RaceTrack.CHECKPOINTS, "a dot a checkpoint")
		-- The row still fits the 146 px after the strip's chips (RaceHud: 268 - 122, #1756).
		t.expect(RaceTrack.CHECKPOINTS * RacePips.PITCH - 4 <= 146, "the row fits the strip")
		pips.set(4)
		local lit, accent = 0, 0
		for _, n in made do
			if string.find(n.Name, "^Pip%d+$") and n.BackgroundTransparency == 0 then
				lit += 1
				if n.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent) then
					accent += 1
				end
			end
		end
		t.expect(lit == 4, "four lit")
		t.expect(accent == 4, "the lit pips fill accent")
		t.expect(
			pips.dots[5].BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent),
			"the next pip is marked"
		)
	end)

	t.test("step pulses the next checkpoint's dot", function()
		local rbx, _ = FakeUi.world()
		local pips = RacePips.build(rbx, Theme, RaceTrack, {})
		pips.set(4)
		pips.step(0)
		local lo = pips.dots[5].BackgroundTransparency
		pips.step(math.pi / 10) -- sin(0.5)
		t.expect(pips.dots[5].BackgroundTransparency ~= lo, "the next dot pulses")
		t.expect(pips.dots[4].BackgroundTransparency == 0, "filled dots stay lit")
	end)
end
