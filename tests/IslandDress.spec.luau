-- Island dressing (#1168): seeded cliffs and waterfalls round each hand-built island, inside
-- the island's model, so the Patchwork Sky still finds its islands and tilts the dressing too.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local LOBES = { -- a centre disc and two lobes, like the map's islands
	{ x = 0, z = 0, top = 100, radius = 100 },
	{ x = 120, z = 0, top = 100, radius = 60 },
	{ x = 0, z = -110, top = 100, radius = 50 },
}

local function map(): any
	local shipped = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
	for _, island in shipped.Zones:GetChildren() do
		island.WorldPivot = island.WorldPivotData -- Lune reads the saved pivot by this name
	end
	return shipped
end

return function(t)
	t.test("the Kite Rush hub reads as its grass discs, the biggest first", function()
		local hub = map().Zones["1_Meadow_Hub"]
		local discs = IslandDress.discs(hub)
		t.expect(#discs == 10, `{#discs} discs`)
		t.expect(
			math.abs(discs[1].radius - 369) < 1 and math.abs(discs[1].top - 100.5) < 1,
			"centre"
		)
		t.expect(discs[1].radius > discs[2].radius, "sorted")
	end)

	t.test("the reach follows the union of the discs", function()
		t.expect(math.abs(IslandDress.reach(LOBES, 0) - 180) < 1e-6, "out through the east lobe")
		t.expect(math.abs(IslandDress.reach(LOBES, math.pi) - 100) < 1e-6, "the centre disc west")
		t.expect(math.abs(IslandDress.reach(LOBES, -math.pi / 2) - 160) < 1e-6, "the north lobe")
	end)

	t.test("a plan is seeded, banded under the rim and keeps waterfalls off bridges", function()
		local others = { { x = 1000, z = 0 } } -- a bridge heads east
		local a = IslandDress.plan(LOBES, others, MapKit.random(7), 24)
		local b = IslandDress.plan(LOBES, others, MapKit.random(7), 24)
		local c = IslandDress.plan(LOBES, others, MapKit.random(8), 24)
		t.expect(#a.cliffs == 24 * #IslandDress.TIERS, `{#a.cliffs} slabs`)
		t.expect(a.cliffs[5].height == b.cliffs[5].height, "same seed, same island")
		t.expect(a.cliffs[5].height ~= c.cliffs[5].height, "another seed, another island")
		for _, s in a.cliffs do
			t.expect(s.y + s.height / 2 < 100, "every slab hangs below the grass")
			local out = math.sqrt(s.x * s.x + s.z * s.z)
			t.expect(out <= IslandDress.reach(LOBES, s.angle), "and inside the rim")
		end
		t.expect(#a.falls == IslandDress.FALLS, `{#a.falls} waterfalls`)
		for _, f in a.falls do
			local off = math.abs((f.angle + math.pi) % (2 * math.pi) - math.pi)
			t.expect(off > math.rad(IslandDress.CLEAR), "no waterfall on the bridge's heading")
			local out = math.sqrt(f.x * f.x + f.z * f.z) - IslandDress.reach(LOBES, f.angle)
			for _, s in a.cliffs do
				local face = math.sqrt(s.x * s.x + s.z * s.z) + IslandDress.TIERS[s.tier].depth / 2
				local lip = face
					- IslandDress.reach(LOBES, s.angle)
					+ s.height / 2 * math.sin(math.rad(8))
				t.expect(out > lip, "the sheet falls clear of the cliff slabs")
			end
		end
		t.expect(a.falls[1].angle ~= a.falls[2].angle, "two different edges")
	end)

	t.test(
		"the Kite Rush map's 8 islands are dressed within budget and stay Patchwork's",
		function()
			local shipped = map()
			local before = #shipped.Zones:GetChildren()
			local plaza = { x = 500, z = 500 } -- the arcade, as Patchwork's spec places it
			local parts = IslandDress.dress(shipped.Zones, roblox, MapKit, "kite-rush", { plaza })
			local hub = IslandDress.discs(shipped.Zones["1_Meadow_Hub"])[1]
			local toPlaza = math.atan2(plaza.z - hub.z, plaza.x - hub.x)
			t.expect(parts > 0 and parts <= 800, `{parts} parts, budget 800 for a low-end phone`)
			t.expect(#shipped.Zones:GetChildren() == before, "no loose models beside the islands")
			local dressed = {}
			for _, island in shipped.Zones:GetChildren() do
				local dress = island:FindFirstChild("Dress")
				t.expect(dress and dress.Cliffs and dress.Waterfalls, `{island.Name} is dressed`)
				for _, sheet in dress.Waterfalls:GetDescendants() do
					if sheet.Name == "Sheet" and island.Name == "1_Meadow_Hub" then
						local p = sheet.CFrame.Position
						local off = math.atan2(p.Z - hub.z, p.X - hub.x) - toPlaza
						off = math.abs((off + math.pi) % (2 * math.pi) - math.pi)
						t.expect(off > math.rad(IslandDress.CLEAR) - 0.01, "off the plaza's bridge")
					end
				end
				for _, part in dress:GetDescendants() do
					if part:IsA("BasePart") then
						local solid = part.Name == "Tower" or part.Name == "Counter" -- walk round
						t.expect(
							part.Anchored and part.CanCollide == solid,
							"anchored decor, no collision but towers and counters"
						)
						table.insert(dressed, { part = part, at = part.CFrame })
					end
				end
			end
			t.expect(#dressed == parts, "the count is what was built")
			local tags = {
				GetTagged = function(_, tag: string)
					local found = {}
					for _, item in shipped:GetDescendants() do
						if item:HasTag(tag) then
							table.insert(found, item)
						end
					end
					return found
				end,
			}
			local nodes, models =
				Patchwork.find(tags, roblox, nil, roblox.Vector3.new(500, 101, 500))
			t.expect(#nodes == 9, `the arcade and the 8 islands: {#nodes}`)
			local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
			local plan = Patchwork.plan(config, Rules, 0, config.publish.devPlaceId, nodes)
			local lighting = roblox.Instance.new("Lighting")
			lighting.ClockTime, lighting.Brightness = 14, 3
			local undo =
				Patchwork.apply(plan, models, roblox, lighting, roblox.Instance.new("Folder"))
			local moved = 0
			for _, d in dressed do
				moved += if d.part.CFrame ~= d.at then 1 else 0
			end
			t.expect(moved > #dressed / 2, "the event tilts the dressing with its islands")
			undo()
			for _, d in dressed do
				t.expect(d.part.CFrame == d.at, "and puts every piece back")
			end
		end
	)
end
