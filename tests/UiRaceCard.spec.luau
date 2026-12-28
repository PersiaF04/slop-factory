-- UiRaceCard (#1853 R3): the placement card — the place huge, your time, the ghost
-- gap in accent when ahead and close when behind, the tip line, the Again and Leave
-- intents, and render(nil) hiding.
local FakeUi = require("./FakeUi")
local RaceCard = require("../templates/simulator/src/client/ui/RaceCard")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local intents = { again = 0, leave = 0 }
	local card = RaceCard.new({
		rbx = rbx,
		theme = Theme,
		fit = function() end,
		slots = { raceCard = {} },
		layer = function()
			return {}
		end,
		phone = true,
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
	return { card = card, get = get, intents = intents }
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
		r.get("Again").Activated:Fire()
		r.get("Leave").Activated:Fire()
		t.expect(r.intents.again == 1 and r.intents.leave == 1, "the chips fire")
		r.card.hide()
		t.expect(r.get("RaceCard").Visible == false, "hide drops it")
	end)
end
