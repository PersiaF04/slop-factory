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
		icon = function(name)
			local f = roblox.Instance.new("Frame")
			f.Name = `Art_{name}`
			return f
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
local function countLv(scroll: any): number
	local k = 0
	for _, g in scroll:GetChildren() do
		if g.Name:match("^Lv") then
			k += 1
		end
	end
	return k
end
return function(t)
	t.test("the pool stays 61 nodes at any scroll position, re-levelled on scroll", function()
		local m = mount()
		m.api.set({ at = 40, stars = {} })
		t.expect(countLv(m.api.scroll) == 61, "61 pooled nodes")
		m.api.scrollTo(2000)
		t.expect(
			m.api.scroll.Lv1999 ~= nil and m.api.scroll.Lv2000 ~= nil,
			"the pool re-levels around 2000"
		)
		t.expect(countLv(m.api.scroll) == 61, "still 61 at level 2000")
	end)
	t.test("kinds paint: boss bigger with a medallion, bonus clouds, storm dims", function()
		local m = mount()
		m.api.set({ at = 40, stars = {} })
		m.api.scrollTo(20)
		local s = m.api.scroll
		local boss, cloud, storm = s.Lv15, s.Lv12, s.Lv10
		t.expect(boss.Size.X.Offset > s.Lv14.Size.X.Offset, "boss nodes are bigger")
		t.expect(
			boss.UIStroke.Color == roblox.Color3.fromHex(Theme.base[AtlasMap.GOLD])
				and boss.UIStroke.Thickness > 2,
			"a gold rim makes the boss read as a boss"
		)
		t.expect(boss.Medal ~= nil and boss.Medal.Visible, "the Defence medallion marks the boss")
		t.expect(cloud.Cloud.Visible, "bonus is a cloud")
		t.expect(
			storm.BackgroundColor3
					== roblox.Color3.fromHex(Theme.base[AtlasMap.STORM] or AtlasMap.STORM)
				and storm.Num.TextColor3 ~= roblox.Color3.fromHex(Theme.base.ink),
			"storm reads dark"
		)
	end)
	t.test("stars, locks and episode bands paint from set()", function()
		local m = mount()
		m.api.set({ at = 5, stars = { [3] = 2, [5] = 3 } })
		m.api.scrollTo(5)
		local s = m.api.scroll
		t.expect(s.Lv3.Stars.Text == "★★" and s.Lv5.Stars.Text == "★★★", "star lines")
		t.expect(s.Lv6.Lock.Visible and s.Lv6.Num.TextTransparency > 0, "ahead: locked")
		t.expect(
			s.Lv6.Lock.Position.X.Scale < 0.9,
			"the padlock sits inside the face, off the string"
		)
		t.expect(not s.Lv5.Lock.Visible, "at is open")
		local bands, tint1 = 0, nil :: any
		for _, g in s:GetChildren() do
			if g.Name:match("^Band%d+$") and g.Visible and g.BackgroundTransparency < 0.5 then
				bands += 1
				tint1 = tint1 or g.BackgroundColor3
			end
		end
		t.expect(
			bands >= 1
				and tint1
					== roblox.Color3.fromHex(
						Theme.mix(Theme.base[AtlasMap.TINTS[1]], Theme.base.paper, AtlasMap.WASH)
					),
			"episode bands show, tinted"
		)
	end)
	t.test("the kite marker rides `at`; the string meanders", function()
		local m = mount()
		m.api.set({ at = 5, stars = {} })
		m.api.scrollTo(5)
		local kite = m.api.scroll.Kite
		t.expect(kite.Visible, "kite sits on `at`")
		local nextRing = m.api.scroll:FindFirstChild("Next")
		t.expect(
			nextRing
				and nextRing.Visible
				and m.api.scroll.Lv5.UIStroke.Color == roblox.Color3.fromHex(Theme.base.accent),
			"the current level wears the next ring"
		)
		local a, b, c =
			m.api.scroll.Lv4.Position.X.Offset,
			m.api.scroll.Lv5.Position.X.Offset,
			m.api.scroll.Lv6.Position.X.Offset
		t.expect(a ~= b or b ~= c, "the path meanders")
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
