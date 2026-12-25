local MapKit = require("../packages/framework/src/MapKit")

local PROPS = { "mushroom", "boulder", "fern" }

return function(t)
	t.test("seeds are stable per slug and differ between games", function()
		t.expect(MapKit.seed("mossgate-defence") == MapKit.seed("mossgate-defence"))
		t.expect(MapKit.seed("mossgate-defence") ~= MapKit.seed("kite-rush"))
		local a, b = MapKit.random(42), MapKit.random(42)
		for _ = 1, 5 do
			local x = a()
			t.expect(x == b() and x >= 0 and x < 1)
		end
	end)

	t.test("palettes come from the spec's theme", function()
		local palette = MapKit.palette({ primary = "#2f9e44", accent = "#fab005" })
		t.expect(
			palette.primary[1] == 47 and palette.primary[2] == 158 and palette.primary[3] == 68
		)
		t.expect(palette.ground[2] == 86 and palette.light[2] == 197 and palette.accent[1] == 250)
		t.expect(
			MapKit.palette({ primary = "#ffffff", accent = "#000000" }).light[1] == 255,
			"clamped"
		)
	end)

	t.test("scenery is seeded, fills the count and keeps clear of gameplay space", function()
		local reserved = { { 0, 0 }, { 30, 10 } }
		local props = MapKit.scatter(MapKit.seed("mossgate-defence"), PROPS, 12, 200, reserved, 8)
		t.expect(#props == 12, `placed {#props}`)
		for i, prop in props do
			t.expect(
				math.abs(prop.x) <= 100 and math.abs(prop.z) <= 100 and table.find(PROPS, prop.prop)
			)
			for _, point in reserved do
				t.expect(
					(prop.x - point[1]) ^ 2 + (prop.z - point[2]) ^ 2 >= 64,
					"clear of gameplay"
				)
			end
			for j = i + 1, #props do
				t.expect((prop.x - props[j].x) ^ 2 + (prop.z - props[j].z) ^ 2 >= 64, "not stacked")
			end
		end
		local again = MapKit.scatter(MapKit.seed("mossgate-defence"), PROPS, 12, 200, reserved, 8)
		t.expect(again[5].x == props[5].x and again[5].prop == props[5].prop, "same game, same map")
		local other = MapKit.scatter(MapKit.seed("kite-rush"), PROPS, 12, 200, reserved, 8)
		t.expect(other[1].x ~= props[1].x, "another game, another map")
		t.expect(#MapKit.scatter(1, PROPS, 50, 10, {}, 8) < 50, "gives up when the area is full")
	end)
end
