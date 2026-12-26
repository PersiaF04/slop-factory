-- Space islands (#977): the island plan in shared/Space is deterministic and every space
-- zone's built pad sits on its island, high above the ground map, with no walkway.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")
local Space = require("../templates/simulator/src/shared/Space")
local World = require("../templates/simulator/src/server/World")

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

	t.test("the island plan is deterministic, high and spread out", function()
		local a, b = Space.islands(config), Space.islands(config)
		t.expect(#a > 0, "space zones in the spec")
		t.expect(#a == #b, "same island count every call")
		for i, island in a do
			local again = b[i]
			t.expect(island.x == again.x and island.y == again.y and island.z == again.z)
			t.expect(island.y >= Space.BASE_Y, `{island.zone.id} at y>={Space.BASE_Y}`)
			t.expect(island.zone.space, `{island.zone.id} flagged space`)
			t.expect((island.zone.rebirths or 0) >= 100, `{island.zone.id} gated by rebirths`)
		end
		for i = 1, #a - 1 do
			for j = i + 1, #a do
				local flat = (a[i].x - a[j].x) ^ 2 + (a[i].z - a[j].z) ^ 2
				t.expect(
					flat > World.PAD * World.PAD or math.abs(a[i].y - a[j].y) > 200,
					`islands {i} and {j} clear of each other`
				)
			end
		end
	end)

	t.test("Space.at finds the island under a position; isHigh gates the sky swap", function()
		local v3 = roblox.Vector3.new
		local moon
		for _, island in Space.islands(config) do
			if island.zone.lowGravity then
				moon = island
			end
		end
		t.expect(moon ~= nil, "a low-gravity island exists")
		local hit = Space.at(config, v3(moon.x, moon.y + 10, moon.z))
		t.expect(hit ~= nil and hit.id == moon.zone.id, "standing on the Moon finds it")
		t.expect(Space.at(config, v3(0, 0, 0)) == nil, "the plaza is not space")
		t.expect(
			Space.at(config, v3(moon.x, moon.y - 500, moon.z)) == nil,
			"well below an island is not that island"
		)
		t.expect(Space.isHigh(Space.BASE_Y) and not Space.isHigh(300))
	end)

	t.test("the built world puts each space pad on its island with no walkway", function()
		local built = World.build(config, Rules, MapKit, roblox, nil)
		local zones = built.root.Zones
		for _, island in Space.islands(config) do
			local area = zones:FindFirstChild(island.zone.id)
			t.expect(area ~= nil, island.zone.id)
			local ground = area and area:FindFirstChild("Ground")
			t.expect(ground ~= nil, `{island.zone.id} pad`)
			if ground then
				local p = ground.CFrame.Position
				t.expect(
					math.abs(p.X - island.x) < 0.01
						and math.abs(p.Y - (island.y - 1)) < 0.01
						and math.abs(p.Z - island.z) < 0.01,
					`{island.zone.id} pad on the plan`
				)
			end
			t.expect(area:FindFirstChild("Walkway") == nil, `{island.zone.id}: no walkway`)
			t.expect(area:FindFirstChild("Rock1") ~= nil, `{island.zone.id}: rock underside`)
			t.expect(area:FindFirstChild("Ring") ~= nil, `{island.zone.id}: halo ring`)
			t.expect(built.pads[island.zone.id] == ground, `{island.zone.id}: ZoneSpawn pad`)
		end
		local walkways = 0
		for _, area in zones:GetChildren() do
			if area:FindFirstChild("Walkway") then
				walkways += 1
			end
		end
		t.expect(
			walkways == #config.zones - #Space.islands(config),
			"walkways only between ground zones"
		)
	end)
end
