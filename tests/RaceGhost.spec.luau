-- RaceGhost (#1862 R2): first run reads nil and writes the best; a faster run reports
-- a negative gap and overwrites; slower keeps the best and reports positive.
local RaceGhost = require("../templates/simulator/src/shared/RaceGhost")

return function(t)
	t.test("best time per track on the save", function()
		local data = {}
		t.expect(RaceGhost.read(data, "meadow") == nil, "first run reads nil")
		t.expect(RaceGhost.write(data, "meadow", 92.5) == nil, "first write no gap")
		t.expect(RaceGhost.read(data, "meadow") == 92.5, "best stored")
		t.expect(RaceGhost.write(data, "meadow", 90) == -2.5, "faster gaps negative")
		t.expect(data.raceLaps.meadow == 90, "best overwritten")
		t.expect(RaceGhost.write(data, "meadow", 95) == 5, "slower reports the gap")
		t.expect(data.raceLaps.meadow == 90, "best kept")
		t.expect(RaceGhost.write(nil, "meadow", 10) == nil, "no save, no write")
	end)
end
