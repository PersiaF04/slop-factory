-- ZoneSky (#1168): every Kite Rush island has its own light, each easy on a phone's eyes, the
-- nearest island's look wins, and the Patchwork Sky's storm stays readable too.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local ZoneSky = require("../games/kite-rush/shared/ZoneSky")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

return function(t)
	t.test("each of the map's islands has its own readable look", function()
		local zones =
			roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1].Zones
		for _, island in zones:GetChildren() do
			local zone = ZoneSky.zone(island.Name)
			t.expect(zone and ZoneSky.LOOKS[zone], `{island.Name} has a look`)
		end
		local seen = {}
		for i, look in ZoneSky.LOOKS do
			t.expect(
				look.density <= 0.35 and look.haze <= 2,
				`zone {i}: the far islands still show`
			)
			t.expect(
				math.min(table.unpack(look.tint)) >= 230 and math.abs(look.saturation) <= 0.2,
				`zone {i}: colours read`
			)
			local key = table.concat(look.air, ",") .. "/" .. table.concat(look.horizon, ",")
			t.expect(not seen[key], `zone {i} differs from the others`)
			seen[key] = true
		end
	end)

	t.test("the nearest island's look wins, the hub's when none is near", function()
		local islands =
			{ { zone = 1, x = 0, y = 100, z = 300 }, { zone = 3, x = 2400, y = 226, z = 100 } }
		t.expect(
			ZoneSky.nearest(islands, roblox.Vector3.new(2300, 230, 0)) == ZoneSky.LOOKS[3],
			"peak"
		)
		t.expect(
			ZoneSky.nearest(islands, roblox.Vector3.new(10, 100, 290)) == ZoneSky.LOOKS[1],
			"hub"
		)
		t.expect(ZoneSky.nearest({}, roblox.Vector3.zero) == ZoneSky.LOOKS[1], "the hub by default")
		t.expect(
			ZoneSky.zone("3_StormPeak") == 3 and ZoneSky.zone("Bridges") == nil,
			"zone numbers"
		)
	end)

	-- Persia, 12-27: "the skybox needs to be brighter", so the Patchwork Sky is a bright
	-- afternoon now, not the evening storm this test first pinned.
	t.test("the Patchwork Sky reads as a bright afternoon, not a night wash", function()
		local sky = Patchwork.SKY
		t.expect(
			sky.lighting.ClockTime >= 12 and sky.lighting.ClockTime <= 15,
			"an afternoon clock"
		)
		t.expect(sky.lighting.Brightness >= 3, "bright")
		t.expect(sky.atmosphere.Density <= 0.3 and sky.atmosphere.Haze <= 1, "lighter air")
		t.expect(
			math.min(table.unpack(sky.grade.tint)) >= 240 and sky.grade.Saturation <= 0.25,
			"a light tint"
		)
	end)

	t.test(
		"under the storm each fused patch keeps its own light, halfway to the storm's",
		function()
			local sky, storm = Patchwork.SKY, ZoneSky.STORM
			t.expect(table.concat(storm.air) == table.concat(sky.haze), "the storm's own violet")
			t.expect(table.concat(storm.horizon) == table.concat(sky.horizon), "and green horizon")
			t.expect(storm.density == sky.atmosphere.Density and storm.haze == sky.atmosphere.Haze)
			local seen = {}
			for i, look in ZoneSky.LOOKS do
				local stormed = ZoneSky.STORMED[i]
				for k = 1, 3 do
					local half = (look.air[k] + storm.air[k]) / 2
					t.expect(math.abs(stormed.air[k] - half) < 1e-9, `zone {i}: air halfway`)
				end
				t.expect(
					stormed.tint == look.tint and stormed.saturation == look.saturation,
					"own grade"
				)
				t.expect(
					stormed.density <= 0.35 and stormed.haze <= 2,
					`zone {i}: the quilt still shows`
				)
				local key = table.concat(stormed.air, ",")
				t.expect(not seen[key], `zone {i}'s patch differs from the others under the storm`)
				seen[key] = true
			end
			local islands = { { zone = 3, x = 2400, y = 226, z = 100 } }
			local at = roblox.Vector3.new(2300, 230, 0)
			t.expect(
				ZoneSky.nearest(islands, at, true) == ZoneSky.STORMED[3],
				"stormed while it's up"
			)
			t.expect(ZoneSky.nearest(islands, at, false) == ZoneSky.LOOKS[3], "its own look after")
		end
	)
end
