-- UiAtlasZoom (#1756): the Sky Atlas polish — ± zoom chips spread the string around its
-- centre, a "You" tag rides the marker kite, and locked levels ghost to silhouettes with
-- a "Clear +N" unlock chip.
local Theme = require("../templates/simulator/src/shared/Theme")
local Atlas = require("../templates/simulator/src/shared/Atlas")
local AtlasMap = require("../templates/simulator/src/client/ui/AtlasMap")
local roblox = require("@lune/roblox") :: any

local function mount()
	local taps = {}
	local api = AtlasMap.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		Atlas = Atlas,
		tap = function(b, f)
			taps[b.Name] = f -- instance identity is not interned under Lune
		end,
		icon = function(name)
			local f = roblox.Instance.new("Frame")
			f.Name = `Art_{name}`
			return f
		end,
		layer = roblox.Instance.new("Frame"),
	} :: any)
	return { api = api, taps = taps }
end

return function(t)
	t.test("zoomStep climbs ZOOM.step a tap and clamps at the ends", function()
		t.expect(AtlasMap.zoomStep(1, 1) == AtlasMap.ZOOM.step, "in")
		t.expect(math.abs(AtlasMap.zoomStep(1, -1) - 1 / AtlasMap.ZOOM.step) < 1e-9, "out")
		t.expect(AtlasMap.zoomStep(AtlasMap.ZOOM.hi, 1) == AtlasMap.ZOOM.hi, "the cap")
		t.expect(AtlasMap.zoomStep(AtlasMap.ZOOM.lo, -1) == AtlasMap.ZOOM.lo, "the floor")
	end)

	t.test("the + chip spreads the string and the episode bands with it", function()
		local m = mount()
		m.api.set({ at = 40, stars = {} })
		m.api.scrollTo(40)
		local yBefore, bandBefore =
			m.api.scroll.Lv41.Position.Y.Offset, (m.api.scroll.Band1 :: any).Size.Y.Offset
		m.taps.ZoomIn()
		t.expect(
			m.api.scroll.Lv41.Position.Y.Offset < yBefore,
			"zoomed in, the next level sits further up the canvas"
		)
		t.expect(
			(m.api.scroll.Band1 :: any).Size.Y.Offset > bandBefore,
			"the episode band stretches with the zoom"
		)
		m.taps.ZoomOut()
		t.expect(
			m.api.scroll.Lv41.Position.Y.Offset == yBefore,
			"zooming back out restores the spacing"
		)
	end)

	t.test("a locked level ghosts to a silhouette with its Clear +N chip", function()
		local m = mount()
		m.api.set({ at = 5, stars = {} })
		m.api.scrollTo(5)
		local s, ink = m.api.scroll, roblox.Color3.fromHex(Theme.base.ink)
		t.expect(
			s.Lv6.BackgroundColor3 == ink
				and s.Lv6.Stars.Visible == false
				and s.Lv6.Cost.Text == "Clear +1"
				and s.Lv6.Cost.Visible,
			"level 6: silhouette plus its one-clear chip"
		)
		t.expect(s.Lv8.Cost.Text == "Clear +3", "further locks count the clears away")
		t.expect(not s.Lv4.Cost.Visible and s.Lv4.Stars.Visible, "cleared: no chip, stars show")
	end)

	t.test("the kite carries its You tag over the at level", function()
		local m = mount()
		m.api.set({ at = 5, stars = {} })
		m.api.scrollTo(5)
		local kite = m.api.scroll.Kite
		t.expect(kite.Visible and (kite.You :: any).Text == "You", "the you-are-here tag")
	end)
end
