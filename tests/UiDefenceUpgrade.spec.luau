-- DefenceUpgrade spec (#1812 D3): real numbers, short-Breeze gate, slide-away.
local Defence = require("../templates/simulator/src/shared/Defence")
local Forks = require("../templates/simulator/src/shared/DefenceForks")
local Theme = require("../templates/simulator/src/shared/Theme")
local Sheet = require("../templates/simulator/src/client/ui/DefenceUpgrade")
local roblox = require("@lune/roblox") :: any

return function(t)
	t.test("real dps/range now → next; short Breeze greys the upgrade; nil hides", function()
		local taps, calls = {}, {}
		local api = Sheet.mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			layer = roblox.Instance.new("Frame"),
			defence = Defence,
			forks = Forks,
			tap = function(b, f)
				taps[b.Name] = f
			end,
			upgrade = function(id)
				calls.upgrade = id
			end,
		})
		api.render({ towerId = "thunder_ray", level = 2, bonus = 0.5, breeze = 500 })
		local v = api.root
		t.expect(v.Visible, "sheet shows")
		-- dps = 14 × 1.1 × 1.5 = 23.1 now, 14 × 1.2 × 1.5 = 25.2 next; range stays 20
		t.expect(
			v.Card.Nums.Text == "DPS 23.1 → 25.2 · Range 20 → 20",
			"real: " .. v.Card.Nums.Text
		)
		api.render({ towerId = "gale_moth", level = 2, bonus = 0, breeze = 10 })
		t.expect(v.Card.Upgrade.Text == "Need 80 more", "short: " .. v.Card.Upgrade.Text) -- cost 90
		taps.Upgrade()
		t.expect(calls.upgrade == nil, "short Breeze blocks the tap")
		api.render({ towerId = "gale_moth", level = 2, bonus = 0, breeze = 500 })
		t.expect(v.Card.Upgrade.Text == "Upgrade · 90", "enough: shows cost")
		taps.Upgrade()
		t.expect(calls.upgrade == "gale_moth", "upgrade fires with the tower")
		api.render(nil)
		t.expect(not v.Visible, "render(nil) slides the sheet away")
	end)
end
