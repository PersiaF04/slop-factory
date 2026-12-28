-- DiveMap (#1842 V3): draw() lays the buffered positions as a dotted trail centred on the
-- pad (a long buffer decimates), the island disc scales to the pad inside the reach, and
-- hide() drops the map.
local FakeUi = require("./FakeUi")
local DiveMap = require("../templates/simulator/src/client/ui/DiveMap")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(pts: { any }?)
	local rbx, made = FakeUi.world()
	local m = DiveMap.build(rbx, Theme, rbx.Instance.new("Frame"))
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { m = m, pts = pts or {}, get = get }
end

return function(t)
	t.test("draw() dots a sample inside the map; a long buffer decimates; hide drops it", function()
		local pad = { x = 120, z = 310, r = 12 }
		local pts = {}
		for i = 1, 6 do
			pts[i] = { x = 120 + i * 4, z = 310 - i * 3 }
		end
		local r = rig()
		r.m.draw(pts, pad)
		local shown = 0
		for i = 1, DiveMap.DOTS do
			local dot = r.get(`Dot{i}`)
			if dot.Visible then
				shown += 1
				local x, y = dot.Position.X.Scale, dot.Position.Y.Scale
				t.expect(x >= 0 and x <= 1 and y >= 0 and y <= 1, `dot {i} inside`)
			end
		end
		t.expect(shown == 6 and r.get("Map").Visible, "a dot a sample")
		local wide = {}
		for i = 1, 60 do
			wide[i] = { x = 120 + i, z = 310 }
		end
		r.m.draw(wide, pad)
		shown = 0
		for i = 1, DiveMap.DOTS do
			if r.get(`Dot{i}`).Visible then
				shown += 1
			end
		end
		t.expect(shown == DiveMap.DOTS, "a long buffer decimates")
		r.m.hide()
		t.expect(r.get("Map").Visible == false, "hidden")
	end)
end
