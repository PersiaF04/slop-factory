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
			mode = function(m)
				calls.mode = m
			end,
			sell = function(id)
				calls.sell = id
			end,
			upgrade = function(id)
				calls.upgrade = id
			end,
		})
		api.render({ towerId = "thunder_ray", level = 2, bonus = 0.5, breeze = 500 })
		local v = api.root
		t.expect(v.Visible, "sheet shows")
		t.expect(v.Wrap.Card.AutomaticSize == roblox.Enum.AutomaticSize.Y, "the card hugs its rows")
		-- dps = 14 × 1.1 × 1.5 = 23.1 now, 14 × 1.2 × 1.5 = 25.2 next; range stays 20
		t.expect(
			v.Wrap.Card.Nums.Text == "DPS 23.1 → 25.2 · Range 20 → 20",
			"real: " .. v.Wrap.Card.Nums.Text
		)
		api.render({ towerId = "gale_moth", level = 2, bonus = 0, breeze = 10 })
		t.expect(
			v.Wrap.Card.Upgrade.Text == "Upgrade · 90\nNeed 80 more"
				and v.Wrap.Card.Upgrade.TextColor3:ToHex() == "1E223C",
			"short: two ink lines on the grey, cost 90"
		)
		taps.Upgrade()
		t.expect(calls.upgrade == nil, "short Breeze blocks the tap")
		api.render({ towerId = "gale_moth", level = 2, bonus = 0, breeze = 500 })
		t.expect(v.Wrap.Card.Upgrade.Text == "Upgrade · 90", "enough: shows cost")
		taps.Upgrade()
		t.expect(calls.upgrade == "gale_moth", "upgrade fires with the tower")
		api.render(nil)
		t.expect(not v.Visible, "render(nil) slides the sheet away")
	end)
	t.test("chip cycles the targeting mode; fork tag paints", function()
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
			mode = function(m)
				calls.mode = m
			end,
		})
		api.render({
			towerId = "gale_moth",
			level = 4,
			fork = "needle",
			mode = "first",
			spent = 0,
			breeze = 0,
			warden = 3,
		})
		local v = api.root.Wrap.Card
		t.expect(v.Head.Mode.Text == "Aim: First", "chip label")
		t.expect(v.Head.Mode.BackgroundColor3:ToHex() == "5B3DF5", "chip reads tappable on white")
		taps.Mode()
		t.expect(calls.mode == "strongest", "chip cycles first → strongest")
		t.expect(
			v.Head.Fork.Visible
				and v.Head.Fork.Text == "Needle Gust"
				and v.Head.Fork.BackgroundColor3:ToHex() == "5B3DF5",
			"fork tag is a cream pill in the header"
		)
	end)
	t.test("sell asks once inline, then fires", function()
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
			sell = function(id)
				calls.sell = id
			end,
		})
		api.render({ towerId = "puff_sprite", level = 1, spent = 100, breeze = 0 })
		local v = api.root.Wrap.Card
		t.expect(v.Foot.Sell.Text == "Sell · +70", "70% refund on the label")
		taps.Sell()
		t.expect(calls.sell == nil, "first tap only asks")
		t.expect(v.Foot.SellAsk.Visible and v.Foot.SellYes.Visible, "ask + yes show")
		taps.SellYes()
		t.expect(calls.sell == "puff_sprite", "yes sells the tower")
	end)
	t.test("fork cards open at level 3, lock under Warden 2, tap reports the pick", function()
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
			fork = function(id, f)
				calls.fork = { id, f }
			end,
		})
		local v = api.root.Wrap.Card
		api.render({
			towerId = "gale_moth",
			level = 3,
			mode = "first",
			spent = 0,
			breeze = 0,
			warden = 2,
		})
		t.expect(
			v.ForkRow.Fork1.Visible and v.ForkRow.Fork2.Visible and not v.Upgrade.Visible,
			"two fork cards, no upgrade"
		)
		t.expect(
			v.ForkRow.Fork1.Title.Text == "Cyclone" and v.ForkRow.Fork2.Title.Text == "Needle Gust",
			"fork names"
		)
		t.expect(
			v.ForkRow.Fork2.Nums.Text == 'dps <font color="#ff8a3d">×2.2</font> · range ×1',
			"ink numbers, accent on the up multiplier: " .. v.ForkRow.Fork2.Nums.Text
		)
		t.expect(v.ForkRow.Fork2.Blurb.Text == "One drone, armour shredded", "fork blurb")
		t.expect(
			v.ForkRow.Fork1.BackgroundColor3:ToHex() == "5B3DF5"
				and v.ForkRow.Fork1.Pick.Text == "Pick",
			"fork card is cream with a Pick affordance"
		)
		taps.Fork2()
		t.expect(calls.fork and calls.fork[2] == "needle", "fork tap reports the pick")
		api.render({
			towerId = "gale_moth",
			level = 3,
			mode = "first",
			spent = 0,
			breeze = 0,
			warden = 1,
		})
		t.expect(
			v.ForkLock.Visible and not v.ForkRow.Visible and not v.Upgrade.Visible,
			"locked card at Warden 1"
		)
		api.render({
			towerId = "gale_moth",
			level = 4,
			fork = "needle",
			mode = "first",
			spent = 0,
			breeze = 0,
			warden = 2,
		})
		t.expect(not v.ForkRow.Visible and v.Upgrade.Visible, "forked towers go back to upgrade")
	end)
end
