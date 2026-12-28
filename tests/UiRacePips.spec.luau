-- UiRacePips (#1853 R3): the lap's checkpoint strip — CHECKPOINTS dots, `set` lights
-- the ones passed and dims the rest.
local FakeUi = require("./FakeUi")
local RacePips = require("../templates/simulator/src/client/ui/RacePips")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("CHECKPOINTS dots, lit in order by set(filled)", function()
		local rbx, made = FakeUi.world()
		local pips = RacePips.build(rbx, Theme, RaceTrack, {})
		local count = 0
		for _, n in made do
			if string.find(n.Name, "^Pip%d+$") then
				count += 1
			end
		end
		t.expect(count == RaceTrack.CHECKPOINTS, "a dot a checkpoint")
		pips.set(4)
		local lit = 0
		for _, n in made do
			if string.find(n.Name, "^Pip%d+$") and n.BackgroundTransparency == 0 then
				lit += 1
			end
		end
		t.expect(lit == 4, "four lit")
	end)
end
