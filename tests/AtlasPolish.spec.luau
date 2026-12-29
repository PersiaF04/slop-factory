local Theme = require("../templates/simulator/src/shared/Theme")
local Atlas = require("../templates/simulator/src/shared/Atlas")
local AM = require("../templates/simulator/src/client/ui/AtlasMap")
local Card = require("../templates/simulator/src/client/ui/AtlasLevelCard")
local rbx = require("@lune/roblox") :: any

return function(t)
	t.test("pure maths and mounted Atlas polish + motion gate", function()
		local f, h, x, y = AM.BANNER.fade, AM.BANNER.hold, AM.kiteAt(3.5, 300)
		t.expect(AM.bannerAlpha(0) == 0 and AM.bannerAlpha(f + h * 0.5) == 1)
		t.expect(AM.bannerAlpha(2 * f + h) == 0 and AM.chestAt(6) == nil and AM.chestAt(7) == 20)
		t.expect(AM.chestAt(20) == 60 and math.abs(x - AM.curve(3.5) * 300) < 1e-6)
		t.expect(y == AM.CANVAS - 2.5 * AM.GAP - AM.NODE and Card.revealDelay(1) == 0)
		t.expect(Card.revealDelay(3) > Card.revealDelay(2))
		local on, tw, sp, pop, bob, tms = true, 0, 0, 0, "", {}
		local m: any = {}
		function m.enabled()
			return on
		end
		function m.scale()
			pop += 1
		end
		function m.tween()
			tw += 1
		end
		function m.bob(g: any)
			bob = g.Name
		end
		function m.spring(_: number, fn: (number) -> ())
			local function set(v: number)
				sp += if on then 1 else 0
				fn(v)
			end
			return { snap = fn, set = set }
		end
		local function later(_: number, fn: () -> ())
			table.insert(tms, fn)
		end
		local d: any = { rbx = rbx, Theme = Theme, tokens = Theme.base, Atlas = Atlas, motion = m }
		d.list = require("../templates/simulator/src/shared/MinigameList")
		d.abbreviate = require("../templates/simulator/src/shared/Rules").abbreviate
		d.layer, d.tap, d.idle, d.delay = rbx.Instance.new("Frame"), function() end, m, later
		local api, card = AM.mount(d), Card.new(d)
		local b, s = api.root.EpisodeBanner, card.root.Stars
		t.expect(b.Text == "Episode 1" and tw == 1 and bob == "Diamond")
		api.set({ at = 5, stars = { 3, 3, 3, 3, 3, 3 } })
		t.expect(api.scroll.Chest20.BackgroundTransparency > 0)
		api.set({ at = 8, stars = { 3, 3, 3, 3, 3, 3, 2 } })
		t.expect(api.scroll.Chest20.BackgroundTransparency == 0 and sp == 1)
		t.expect(api.scroll.Kite.Position.X.Offset == math.floor(AM.kiteAt(8, AM.WIDTH)))
		api.scrollTo(50)
		tms[#tms]()
		t.expect(b.Text == "Episode 4" and tw == 3)
		card.set(Atlas.level(3, 1), { stars = 3, reveal = true })
		tms[#tms - 1]()
		t.expect(s.Text == "★★★" and pop == 2)
		on = false
		api.scrollTo(1)
		api.set({ at = 12 })
		tms[#tms]()
		card.set(Atlas.level(3, 1), { stars = 3, reveal = true })
		local ok = tw == 3 and sp == 1 and pop == 2 and not b.Visible
		t.expect(ok and s.Star3.TextTransparency == 0)
	end)
end
