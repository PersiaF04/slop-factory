-- RouteString (#1205): the zone bar's kite string under the Lune roblox fake. The clip follows
-- the fill and the inked string spans the route, ticks light and pop only when the fill passes
-- them, the kite rides the fill's head and hovers, and env.rbx carries what the view reads.
local roblox = require("@lune/roblox")
local View = require("../templates/simulator/src/client/ui/RouteString")
local ZoneRoute = require("../templates/simulator/src/shared/ZoneRoute")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local pops = {}
	local motion = {
		scale = function(gui: any, name: string)
			pops[gui.Name] = (pops[gui.Name] or 0) + (if name == "pulse" then 1 else 100)
		end,
	}
	return View.new({ rbx = roblox, motion = motion }, { theme = Theme, rules = ZoneRoute }), pops
end

return function(t)
	t.test("the client's env.rbx carries every global RouteString and ZoneRoute read", function()
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local block = client:match("\nlocal env = {\n\trbx = (%b{})")
		t.expect(block ~= nil, "found the client's env.rbx table")
		for _, file in { "RouteString", "ZoneRoute" } do -- the zone bar card builds the string
			local view = fs.readFile(`templates/simulator/src/client/ui/{file}.luau`)
			for name in view:gmatch("rbx%.(%w+)") do
				t.expect(block:find(`\n%s*{name} = `) ~= nil, `env.rbx is missing {name} ({file})`)
			end
		end
	end)

	t.test("dots, ticks between them and a kite, starting empty at the route's start", function()
		local route = rig()
		t.expect(route.root:FindFirstChild(`Dot{View.DOTS}`) ~= nil, "dots to the far end")
		t.expect(route.root:FindFirstChild(`Tick{ZoneRoute.SEGMENTS - 1}`) ~= nil)
		t.expect(
			route.root:FindFirstChild(`Tick{ZoneRoute.SEGMENTS}`) == nil,
			"the end is the preview"
		)
		t.expect(route.root.Clip.ClipsDescendants and route.root.Clip.Size.X.Scale == 0)
		t.expect(
			route.kite.Position.X.Scale == 0 and route.kite.Rotation == 45,
			"a diamond at the start"
		)
	end)

	t.test("the fill clips the inked string, the kite rides its head", function()
		local route = rig()
		route.show(0.5)
		local clip = route.root.Clip
		t.expect(
			clip.Size.X.Scale == 0.5 and clip.Inked.Size.X.Scale == 2,
			"the ink spans the route"
		)
		t.expect(route.kite.Position.X.Scale == 0.5)
		route.show(2)
		t.expect(clip.Size.X.Scale == 1, "clamped to the route")
	end)

	t.test("ticks light as the fill reaches them and pop only on the way up", function()
		local route, pops = rig()
		route.show(0.45)
		local lit = Theme.base.premium
		t.expect(route.root.Tick2.BackgroundColor3:ToHex():lower() == lit:sub(2), "tick 2 is lit")
		t.expect(route.root.Tick3.BackgroundColor3:ToHex():lower() ~= lit:sub(2), "tick 3 waits")
		t.expect(pops.Tick1 == 1 and pops.Tick2 == 1 and pops.Tick3 == nil, "passed ticks pop once")
		route.show(0.03) -- an unlock: the route starts over
		t.expect(pops.Tick1 == 1, "a drop pops nothing")
	end)

	t.test("the kite hovers off the string and tilts, and settles back", function()
		local route = rig()
		route.show(0.3)
		route.hover(-0.1, 6)
		t.expect(math.abs(route.kite.Position.Y.Scale - 0.4) < 1e-6 and route.kite.Rotation == 51)
		route.hover(0, 0)
		t.expect(
			route.kite.Position.Y.Scale == 0.5
				and math.abs(route.kite.Position.X.Scale - 0.3) < 1e-6
		)
	end)
end
