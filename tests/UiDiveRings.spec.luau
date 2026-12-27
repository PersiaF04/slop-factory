-- Kite Dive's ring trail (#1167): level hoops where Skydive.path puts them, the next in the
-- accent, a counted ring gone, and nothing left behind on clear.
local DiveRings = require("../templates/simulator/src/client/ui/DiveRings")
local FakeUi = require("./FakeUi")
local Skydive = require("../templates/simulator/src/shared/Skydive")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")

local SPEC = {
	drift = 240,
	height = 700,
	rings = { count = 3, radius = 12 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
}

return function(t)
	t.test("hoops on Skydive.path; the next glows in the accent; counted ones go", function()
		local rbx, made, instance = FakeUi.world()
		local world = instance("Folder")
		local rings = DiveRings.new({ rbx = rbx, spec = SPEC, tokens = Theme.base, world = world })
		local drop, land = { x = 240, y = 800, z = 300 }, { x = 0, y = 100, z = 300 }
		local path = Skydive.path(SPEC, drop, land, 7)
		rings.show(path)
		t.expect(#FakeUi.all(made, "Model", true) == 3, "one hoop per ring")
		local beads = world:FindFirstChild("DiveRing1"):GetChildren()
		t.expect(#beads == DiveRings.BEADS, "a full hoop")
		local centre = roblox.Vector3.new(path[1].x, path[1].y, path[1].z)
		for _, bead in beads do
			t.expect(math.abs(bead.Position.Y - path[1].y) < 1e-3, "level")
			t.expect(math.abs((bead.Position - centre).Magnitude - 12) < 1e-3, "on the radius")
			t.expect(not bead.CanCollide and bead.Anchored, "never in the way")
		end
		local accent = roblox.Color3.fromHex(Theme.base.accent)
		t.expect(beads[1].Color == accent, "ring 1 is next")
		rings.pass(1)
		t.expect(world:FindFirstChild("DiveRing1") == nil, "ring 1 counted: gone")
		t.expect(world:FindFirstChild("DiveRing2"):GetChildren()[1].Color == accent, "then ring 2")
		rings.pass(3)
		local paper = roblox.Color3.fromHex(Theme.base.paper)
		t.expect(
			world:FindFirstChild("DiveRing2"):GetChildren()[1].Color == accent,
			"missed: still next"
		)
		t.expect(world:FindFirstChild("DiveRing3") == nil and paper ~= accent, "3 counted too")
		rings.show(path)
		t.expect(#FakeUi.all(made, "Model", true) == 3, "a new trail replaces the old")
		rings.clear()
		t.expect(#FakeUi.all(made, "Model", true) == 0, "cleared")
	end)
end
