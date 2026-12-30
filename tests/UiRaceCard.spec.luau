-- UiRaceCard (#1853 R3): the placement card — the place huge, your time, the ghost
-- gap in accent when ahead and close when behind, the tip line, the Again and Leave
-- intents, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RaceCard = require("../templates/simulator/src/client/ui/RaceCard")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(scale: number?)
	local rbx, made = FakeUi.world()
	local intents = { again = 0, leave = 0 }
	local st = { scale = scale } -- mutable: the scale is re-read on every result
	local card = RaceCard.new({
		rbx = rbx,
		theme = Theme,
		fit = function() end,
		slots = { raceCard = {} },
		layer = function()
			return {}
		end,
		phone = true,
		close = "×",
		scale = scale and function()
			return st.scale
		end,
		motion = { scale = function() end, tween = function() end },
		again = function()
			intents.again += 1
		end,
		leave = function()
			intents.leave += 1
		end,
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { card = card, get = get, intents = intents, st = st }
end

return function(t)
	t.test("the place, the time, the ghost gap colours and the chips", function()
		local r = rig()
		r.card.result({ place = 2, time = 92.4, gap = -0.8, tip = "2 boost rings missed" })
		t.expect(r.get("Place").Text == "2nd", "the place")
		t.expect(r.get("Time").Text == "1:32.40", "the time")
		t.expect(r.get("Gap").Text == "-0.8 s", "the gap")
		t.expect(r.get("Gap").TextColor3 == r.get("Again").BackgroundColor3, "ahead in accent")
		t.expect(r.get("Tip").Text == "2 boost rings missed", "the tip")
		r.card.result({ place = 4, time = 95.6, gap = 1.2, tip = "draft the leader" })
		t.expect(r.get("Place").Text == "4th" and r.get("Gap").Text == "+1.2 s", "behind")
		t.expect(r.get("Gap").TextColor3 ~= r.get("Again").BackgroundColor3, "behind in close")
		-- R7: PaperPanel face; a DNF (gap nil) hides the gap line — no "+0.0 s".
		t.expect(r.get("Face") ~= nil, "the torn-paper face")
		r.card.result({ place = 5, time = 0, tip = "ran out of time" })
		t.expect(r.get("Gap").Visible == false, "DNF drops the gap line")
		t.expect(r.get("Reward").Visible == false, "no prize off the podium")
		r.card.result({ place = 1, time = 88.0, gap = -2.1, tip = "clean run" })
		t.expect(r.get("Gap").Visible == true and r.get("Gap").Text == "-2.1 s", "gap back")
		r.get("Again").Activated:Fire()
		r.get("Leave").Activated:Fire()
		t.expect(r.intents.again == 1 and r.intents.leave == 1, "the chips fire")
		r.card.hide()
		t.expect(r.get("RaceCard").Visible == false, "hide drops it")
	end)

	t.test("the personal-best line renders, accents a new best and hides without one", function()
		local r = rig()
		r.card.result({ place = 2, time = 92.4, gap = 3.6, best = 88.2 })
		t.expect(r.get("Best").Visible, "the PB line shows")
		t.expect(r.get("Best").Text == "Best 1:28.20", "the saved best")
		t.expect(
			r.get("Best").TextColor3 ~= r.get("Again").BackgroundColor3,
			"a standing best stays in ink"
		)
		r.card.result({ place = 1, time = 88.2, gap = -0.6, best = 88.2, newBest = true })
		t.expect(r.get("Best").Text == "Best 1:28.20", "the PB updates when beaten")
		t.expect(
			r.get("Best").TextColor3 == r.get("Again").BackgroundColor3,
			"a new best goes accent"
		)
		r.card.result({ place = 5, time = 0, tip = "ran out of time" })
		t.expect(not r.get("Best").Visible, "no recorded best hides the line")
	end)

	t.test("the medal hero, the paid prize and the device-scale text (#1862)", function()
		local r = rig(1) -- mount before the device settles; the render lifts it
		r.st.scale = 1.7 -- the tablet scale (#1914: a captured scale floors at mount)
		r.card.result({
			place = 1,
			time = 92.4,
			gap = -0.8,
			reward = { amount = 25, currency = "Gems" },
			tip = "",
		})
		t.expect(r.get("Medal") ~= nil and r.get("Place").Parent == r.get("Medal"), "a medal")
		t.expect(r.get("Place").TextSize >= 48, "the hero place at 48+ px")
		t.expect(r.get("Time").TextSize >= 28, "the time at 28 px")
		t.expect(
			r.get("Gap").TextSize >= 18 and r.get("Tip").TextSize >= 18,
			"labels at 18+ px through the scale"
		)
		t.expect(r.get("Reward").Text == "+25 Gems" and r.get("Reward").Visible, "the prize")
		-- Phones floor the same rows at 30 / 17 / 14.
		local phone = rig(1)
		phone.card.result({ place = 1, time = 1, reward = { amount = 10, currency = "Gems" } })
		t.expect(
			phone.get("Place").TextSize == 30 and phone.get("Gap").TextSize == 14,
			"the phone floor"
		)
		phone.st.scale = 1.7 -- a late viewport settle re-reads on the next card
		phone.card.result({ place = 2, time = 1 })
		t.expect(phone.get("Place").TextSize == 51, "re-read on every render")
	end)
end
