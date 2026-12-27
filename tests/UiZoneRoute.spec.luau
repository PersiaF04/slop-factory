-- ZoneRoute (#1205): the zone bar card under the Lune roblox fake. The emblem, the veiled
-- preview and the line between them, the kite hovering on step; an unlock rebuilds the emblems
-- and restarts the kite; every zone owned leaves no preview.
local roblox = require("@lune/roblox")
local View = require("../templates/simulator/src/client/ui/ZoneRoute")
local ZoneRoute = require("../templates/simulator/src/shared/ZoneRoute")
local Theme = require("../templates/simulator/src/shared/Theme")
local ZONES = {
	{ id = "meadow", name = "Meadow", cost = 0 },
	{ id = "cliffs", name = "Windy Cliffs", cost = 100 },
	{ id = "moon", name = "Moon", cost = 1000, space = true },
}

local function rig(live: boolean)
	local pops, fills, line = {}, {}, roblox.Instance.new("TextLabel")
	local motion = {
		enabled = function()
			return live
		end,
		scale = function(gui: any)
			pops[gui.Name] = (pops[gui.Name] or 0) + 1
		end,
		spring = function(_, onValue: (number) -> ())
			local function go(x: number)
				table.insert(fills, x)
				onValue(x)
			end
			return { set = go, snap = go }
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
	}
	local bar = View.new({ rbx = roblox, motion = motion }, {
		config = { zones = ZONES },
		rules = ZoneRoute,
		theme = Theme,
		zoneTheme = require("../templates/simulator/src/shared/ZoneTheme"),
		iconArt = require("../templates/simulator/src/client/ui/IconArt"),
		route = require("../templates/simulator/src/client/ui/RouteString"),
		text = line,
	})
	local function show(owned: { [string]: boolean }, balance: number)
		local state = ZoneRoute.state(ZONES, function(id)
			return owned[id] == true
		end, balance)
		bar.set(state, ZoneRoute.label(state, "All zones!"))
		return bar.root, bar.root:FindFirstChild("Next")
	end
	return bar, show, { pops = pops, fills = fills, line = line }
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4 -- float32 properties
end

return function(t)
	t.test("the emblem, a preview and the line between them", function()
		local _, show, seen = rig(true)
		local root, preview = show({}, 40)
		t.expect(root.Here and preview and near(preview.Size.X.Scale, View.NEXT))
		t.expect(seen.line.Parent == root and seen.line.Text == "Windy Cliffs 40%", seen.line.Text)
		t.expect(seen.pops.Here == nil, "the first emblem shows without a bump")
	end)

	t.test("the kite hovers on the wind loop's step", function()
		local bar, show = rig(true)
		show({}, 30)
		local kite = bar.root.RouteString.Kite
		bar.step(0.4, 1)
		local lift, tilt = ZoneRoute.bob(0.4, 1)
		t.expect(near(kite.Position.Y.Scale, 0.5 + lift) and near(kite.Rotation, 45 + tilt))
	end)

	t.test("an unlock rebuilds the emblems, bumps the new zone and restarts the kite", function()
		local _, show, seen = rig(true)
		local root = show({}, 100)
		local old = root.Here
		show({ cliffs = true }, 0)
		local heres = 0
		for _, child in root:GetChildren() do
			heres += if child.Name == "Here" then 1 else 0
		end
		t.expect(heres == 1 and root.Here ~= old and seen.pops.Here == 1, "one new emblem")
		local f = seen.fills
		t.expect(f[#f - 1] == 0 and f[#f] == ZoneRoute.MIN_FILL, "the kite starts over")
		local _, none = show({ cliffs = true, moon = true }, 0)
		t.expect(none == nil and f[#f] == 1 and seen.line.Text == "All zones!", "every zone owned")
	end)
end
