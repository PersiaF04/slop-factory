-- DefencePlace spec (#1893 L3): the pointer's board point snaps to the 4-stud grid, the
-- ghost hears {x, z, ok, ring} (the ring grown by rangeBonus on a ledge), the why chip
-- names each refusal, Build only fires on green, Cancel backs out, render(nil) hides.
local DefenceMaps = require("../templates/simulator/src/shared/DefenceMaps")
local Theme = require("../templates/simulator/src/shared/Theme")
local DefencePlace = require("../templates/simulator/src/client/ui/DefencePlace")
local roblox = require("@lune/roblox") :: any

local MAP = DefenceMaps.MAPS.meadow
local function mount(ghosts: { any }, taps: { [string]: () -> () }, placed: { any })
	return DefencePlace.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		layer = roblox.Instance.new("Frame"),
		Fit = { apply = function() end },
		slot = {},
		maps = DefenceMaps,
		phone = true,
		ghost = function(x, z, ok, ring)
			table.insert(ghosts, { x = x, z = z, ok = ok, ring = ring })
		end,
		place = function(uid, x, z)
			table.insert(placed, { uid = uid, x = x, z = z })
		end,
		cancel = function()
			table.insert(placed, "cancel")
		end,
		bind = function(b, fn)
			taps[b.Name] = fn
		end,
	})
end

return function(t)
	t.test("the ghost snaps, paints ok and grows the ring on a ledge", function()
		local ghosts, taps, placed = {}, {}, {}
		local api = mount(ghosts, taps, placed)
		api.render({ aim = { x = 77, z = -83 }, map = MAP, towers = {}, range = 20 })
		local g = ghosts[1]
		t.expect(g.x == 76 and g.z == -84, "snapped to the 4-stud grid")
		t.expect(g.ok and g.ring == 20, "flat ground: full ring")
		t.expect(api.root.Visible and not api.root.Why.Visible, "green: no why chip")
		api.render({ aim = { x = 0, z = -35 }, map = MAP, towers = {}, range = 20 }) -- the central hill
		g = ghosts[#ghosts]
		t.expect(g.ok and g.ring == 24, "a ledge grows the ring x1.2")
		api.render(nil)
		t.expect(not api.root.Visible, "render(nil) hides")
		t.expect(ghosts[#ghosts].x == nil, "the ghost parks too")
	end)

	t.test("each refusal names its why; Build only fires on green", function()
		local ghosts, taps, placed = {}, {}, {}
		local api = mount(ghosts, taps, placed)
		local function whyAt(x, z, towers)
			api.render({ aim = { x = x, z = z }, map = MAP, towers = towers or {}, range = 20 })
			return api.root.Why.Text, ghosts[#ghosts].ok
		end
		t.expect(select(2, whyAt(-110, -70)) == false, "on the path refuses")
		t.expect(whyAt(-110, -70) == "On the path", "why: path")
		t.expect(whyAt(70, 95) == "Blocked ground", "why: blocked") -- the ravine
		t.expect(whyAt(-200, 0) == "Off the board", "why: edge")
		t.expect(whyAt(100, -80, { { 100, -82 } }) == "Too close to a tower", "why: tower")
		taps.Yes()
		t.expect(#placed == 0, "Build won't fire while red")
		api.render({ aim = { x = 76, z = -84 }, map = MAP, towers = {}, range = 20, uid = "tower7" })
		taps.Yes()
		t.expect(
			#placed == 1 and placed[1].uid == "tower7" and placed[1].x == 76 and placed[1].z == -84,
			"Build sends the remote's {uid, x, z} tuple on snapped studs"
		)
		taps.No()
		t.expect(placed[2] == "cancel" and not api.root.Visible, "Cancel backs out")
	end)
end
