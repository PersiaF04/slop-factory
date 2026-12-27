-- Zone gates in the world (#1193): headings toward each island, and a paper archway per spot,
-- tagged, anchored, streamed whole, facing out, with a touch-only veil.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Config = require("../games/kite-rush/Config")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local GateWorld = require("../templates/simulator/src/server/GateWorld")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")

return function(t)
	t.test("headings point at known islands and spread the rest through the gaps", function()
		local zones = { { id = "a" }, { id = "b" }, { id = "c" } }
		local h = ZoneGates.headings(zones, { a = 0 })
		t.expect(#h == 3 and h[1].zone == "a" and h[1].angle == 0)
		t.expect(math.abs(h[2].angle - math.pi) < 1e-9, "the widest gap is opposite")
		local third = h[3].angle
		t.expect(math.abs(third - math.pi / 2) < 1e-9 or math.abs(third - 1.5 * math.pi) < 1e-9)
		t.expect(ZoneGates.headings(zones, {})[1].angle == 0, "nothing known: start at 0")
	end)

	t.test(
		"each spot gets a tagged paper archway facing out, walked through by its veil",
		function()
			local island = roblox.Instance.new("Model")
			local spots = { { zone = "cliffs", x = 100, z = 0, angle = 0 } }
			table.insert(spots, { zone = "peak", x = 0, z = -100, angle = -math.pi / 2 })
			local root = GateWorld.build(roblox, Theme, island, spots, 50, function()
				return Theme.zoneHue.cliff
			end)
			t.expect(root.Parent == island and #root:GetChildren() == 2)
			for _, s in spots do
				local gate = root[s.zone]
				t.expect(gate:HasTag(ZoneGates.TAG) and gate:GetAttribute("Zone") == s.zone)
				t.expect(gate.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)
				local parts = gate:GetChildren()
				t.expect(#parts == 19, `{s.zone}: {#parts} parts`)
				for _, p in parts do
					t.expect(
						p.Anchored and p.CFrame.Position.Y >= 50,
						`{p.Name} anchored on the grass`
					)
				end
				t.expect(gate.Veil.CanTouch and not gate.Veil.CanCollide, "walk through the veil")
				local foot = gate.Step.CFrame
				local out = roblox.Vector3.new(s.x, 0, s.z).Unit
				t.expect(foot.LookVector:Dot(out) > 0.99, `{s.zone} faces out`)
			end
		end
	)

	t.test("every Kite Rush paid zone gets a gate on the dressed hub, off its paths", function()
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		local also = { { x = 500, z = 500 } } -- the arcade plaza's bridge
		IslandDress.dress(map.Zones, roblox, MapKit, "kite-rush", also)
		local paid = #ZoneGates.zones(Config)
		t.expect(GateWorld.start(map, Config, roblox, also) == paid, "all placed")
		local hub = map.Zones["1_Meadow_Hub"]
		local c = IslandDress.discs(hub)[1]
		local cliffs = hub.ZoneGates.cliffs.Step.CFrame.Position
		local island = IslandDress.discs(map.Zones["2_WindyCliffs"])[1]
		local want = math.atan2(island.z - c.z, island.x - c.x)
		local got = math.atan2(cliffs.Z - c.z, cliffs.X - c.x)
		local off = math.abs((got - want + math.pi) % (2 * math.pi) - math.pi)
		t.expect(off <= math.rad(ZoneGates.SWEEP), "the Windy Cliffs gate looks at its island")
		t.expect(#hub.ZoneGates:GetChildren() == paid)
		t.expect(GateWorld.start({ Zones = roblox.Instance.new("Folder") }, Config, roblox) == 0)
	end)
end
