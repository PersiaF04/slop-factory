-- Hatch nudge (#1756): the stall detector's pure rules — parked at a locked gate for STALL
-- seconds without ever hatching fires one toast, once ever; it names the nearest egg.
local HatchNudge = require("../templates/simulator/src/shared/HatchNudge")

local GATES = {
	{ zone = "cliffs", x = 100, z = 0 },
	{ zone = "peak", x = 0, z = 100 },
}
local EGGS = {
	{ id = "meadow", name = "Breeze Egg", x = 30, z = -26 },
	{ id = "cliffs", name = "Cliffside Egg", x = 400, z = 0 },
}
local function unlocked(zoneId: string): boolean
	return zoneId == "cliffs"
end

return function(t)
	t.test("a locked gate within NEAR studs stalls the player; open and far gates don't", function()
		local at = { x = 100 + HatchNudge.NEAR - 1, z = 0 }
		t.expect(HatchNudge.stalledAt(GATES, at, unlocked) == GATES[1], "at the locked gate")
		local open = HatchNudge.stalledAt(GATES, { x = 0, z = 100 }, unlocked)
		t.expect(open == nil, "an open gate is no stall")
		local far = HatchNudge.stalledAt(GATES, { x = 0, z = 0 }, unlocked)
		t.expect(far == nil, "nowhere near a gate")
	end)

	t.test("shouldNudge waits for the stall, skips hatched saves, fires once", function()
		t.expect(not HatchNudge.shouldNudge(HatchNudge.STALL - 1, false, false), "not yet")
		t.expect(HatchNudge.shouldNudge(HatchNudge.STALL, false, false), "the nudge fires")
		t.expect(HatchNudge.shouldNudge(HatchNudge.STALL * 2, false, false), "longer stalls too")
		t.expect(not HatchNudge.shouldNudge(HatchNudge.STALL * 2, true, false), "hatched")
		t.expect(not HatchNudge.shouldNudge(HatchNudge.STALL * 2, false, true), "once ever")
	end)

	t.test("hatched reads the save's hatch counter, not the inventory", function()
		t.expect(not HatchNudge.hatched({}), "a fresh save")
		t.expect(HatchNudge.hatched({ hatched = 3 }), "hatched before")
		t.expect(not HatchNudge.hatched(nil), "no save yet")
	end)

	t.test("nearestEgg picks the closest stand, nil on an empty list", function()
		t.expect(HatchNudge.nearestEgg(EGGS, { x = 0, z = 0 }) == EGGS[1], "the hub egg")
		t.expect(HatchNudge.nearestEgg(EGGS, { x = 390, z = 0 }) == EGGS[2], "the zone egg")
		t.expect(HatchNudge.nearestEgg({}, { x = 0, z = 0 }) == nil, "no stands")
	end)

	t.test("the hint names the egg and the train currency", function()
		t.expect(
			HatchNudge.hint(EGGS[1], "Breeze")
				== "Hatch critters to multiply your Breeze — the Breeze Egg is nearest"
		)
	end)
end
