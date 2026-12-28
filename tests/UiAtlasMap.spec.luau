-- UiAtlasMap (#1790 part 1): the virtualised node pool — 61 nodes cover the levels around
-- the scroll centre at any level, and a tap on an open node fires the pick with its level.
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
			taps[#taps + 1] = { b = b, f = f } -- instance identity is not interned under Lune
		end,
		layer = roblox.Instance.new("Frame"),
	} :: any)
	local function press(name: string)
		for _, p in taps do
			if p.b.Name == name then
				p.f()
				return
			end
		end
		error(`no node {name}`, 2)
	end
	return { api = api, press = press }
end
return function(t)
	t.test("the pool stays 61 nodes at any scroll position, re-levelled on scroll", function()
		local m = mount()
		m.api.set({ at = 40, stars = {} })
		local kids = 0
		for _, g in m.api.scroll:GetChildren() do
			if g.Name:match("^Lv") then
				kids += 1
			end
		end
		t.expect(kids == 61, "61 pooled nodes")
		m.api.scrollTo(2000)
		t.expect(
			m.api.scroll.Lv1999 ~= nil and m.api.scroll.Lv2000 ~= nil,
			"the pool re-levels around 2000"
		)
		local pooled = 0
		for _, g in m.api.scroll:GetChildren() do
			if g.Name:match("^Lv") then
				pooled += 1
			end
		end
		t.expect(pooled == 61, "still 61 at level 2000")
	end)
	t.test("the string links nodes and scrollTo centres the level at 60%", function()
		local m = mount()
		m.api.set({ at = 40, stars = {} })
		m.api.scrollTo(5)
		local link = m.api.scroll:FindFirstChild("Link31") -- centre's link: level 5 to 6
		t.expect(link ~= nil and link.Visible and link.Size.X.Offset > 0, "links draw the string")
		t.expect(not m.api.scroll.Link3.Visible, "links under level 1 hide")
		m.api.scrollTo(1)
		local n1 = m.api.scroll.Lv1.Position.Y.Offset
		local expected = n1 - 640 * 0.6 -- the spec's fallback viewport is 640px
		t.expect(math.abs(m.api.scroll.CanvasPosition.Y - expected) < 1, "level 1 rests 60% down")
	end)
	t.test("onPick fires with the tapped level; locked nodes stay put", function()
		local m = mount()
		m.api.set({ at = 5, stars = {} })
		m.api.scrollTo(5)
		local got = {}
		m.api.onPick(function(n)
			got[#got + 1] = n
		end)
		m.press("Lv3")
		m.press("Lv7") -- ahead of `at`: locked, no pick
		t.expect(#got == 1 and got[1] == 3, "picks the open level only")
	end)
end
