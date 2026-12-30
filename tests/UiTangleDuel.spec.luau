-- TangleDuelHud (#1756): the versus chips on the bar, the centred countdown slot, the
-- once-only end burst and the ResultCard wiring (guided practice skips it: the hub's
-- card already plays through MinigameResult).
local roblox = require("@lune/roblox") :: any
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local Hud = require("../templates/simulator/src/client/ui/TangleDuelHud")

local function rig()
	local r = { bursts = {}, played = {} }
	r.hud = Hud.mount({
		rbx = roblox,
		theme = Theme,
		Fit = { apply = function() end },
		bar = roblox.Instance.new("TextButton"),
		layer = roblox.Instance.new("Frame"),
		countSlot = Slots.tangleCount,
		phone = true,
		currency = "Breeze",
		card = {
			play = function(result: any)
				table.insert(r.played, result)
			end,
		},
		intents = { again = function() end, leave = function() end },
		burst = function(won: boolean)
			table.insert(r.bursts, won)
		end,
	})
	return r
end

return function(t)
	t.test("the versus chips render both sides; drains track the window", function()
		local r = rig()
		r.hud.duel({ rival = "Sky Ace", window = 4 })
		local me, rival = r.hud.me, r.hud.rival
		t.expect(r.hud.count.Visible, "the duel is live")
		t.expect(me.name.Text == "You" and rival.name.Text == "Sky Ace", "both players named")
		r.hud.step(2)
		t.expect(math.abs(rival.drain.Size.X.Scale - 0.4) < 1e-6, "rival drain half")
		r.hud.tapped()
		r.hud.step(0.8)
		t.expect(
			math.abs(me.drain.Size.X.Scale - 0.4) < 1e-6
				and math.abs(rival.drain.Size.X.Scale - 0.16) < 1e-6,
			"my drain holds where I tapped"
		)
		r.hud.clear()
		t.expect(not r.hud.count.Visible, "clear hides the countdown")
	end)

	t.test("the countdown digit sits on a centred slot inside the safe area", function()
		local r = rig()
		r.hud.duel({ rival = "Sky Ace", window = 3 })
		r.hud.step(2.3)
		t.expect(r.hud.count.Visible and r.hud.count.Text == "3", "ceil digit shows")
		r.hud.step(0)
		t.expect(not r.hud.count.Visible, "it hides at the deadline")
		t.expect(r.hud.count:GetAttribute("KitTransient") == true, "marked for the sweep")
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local rect = Fit.rect(Slots.tangleCount, area)
		t.expect(
			rect.x >= area.x
				and rect.y >= area.y
				and rect.x + rect.width <= area.x + area.width
				and rect.y + rect.height <= area.y + area.height,
			"tangleCount inside the safe area"
		)
	end)

	t.test("the end phase bursts once and plays the card; guided duels don't", function()
		local r = rig()
		r.hud.duel({ rival = "Sky Ace", window = 3 })
		r.hud.result({ won = true, breeze = 40 })
		r.hud.result({ won = true, breeze = 40 })
		t.expect(#r.bursts == 1 and r.bursts[1] == true, "the win burst fired once")
		local res = r.played[1]
		t.expect(
			#r.played == 1
				and res.outcome == "win"
				and res.score == 40
				and res.rewards[1].currency == "Breeze",
			"the card played once with its breeze"
		)
		r.hud.duel({ window = 3, guided = true }) -- no rival: the coach bot
		r.hud.result({ won = false, breeze = 0 })
		t.expect(#r.bursts == 2 and r.bursts[2] == false, "a lose burst still fires")
		t.expect(#r.played == 1, "guided practice already cards through MinigameResult")
	end)
end
