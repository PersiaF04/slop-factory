-- UiGiftTimeline (#1756): the phone-first playtime-gifts timeline inside the Daily card.
local Config = require("../games/kite-rush/Config")
local GiftTimeline = require("../templates/simulator/src/client/ui/GiftTimeline")
local RetentionGoals = require("../templates/simulator/src/shared/RetentionGoals")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

local function rig(now: number)
	local s = { now = now, taps = {}, claimed = {}, pulses = 0, motion = true }
	local motion: any = {}
	function motion.enabled()
		return s.motion
	end
	function motion.scale()
		s.pulses += 1
	end
	local view = GiftTimeline.new({ rbx = roblox, motion = motion }, {
		logic = RetentionGoals,
		theme = Theme,
		config = Config,
		abbreviate = tostring,
		now = function()
			return s.now
		end,
		tap = function(btn, fn)
			s.taps[btn.Name] = fn
		end,
		claim = function(slot)
			table.insert(s.claimed, slot)
		end,
	})
	return view, s
end

return function(t)
	t.test("rows run in unlock order, count down per gift and mark the claimed", function()
		local view, s = rig(1000 + 5 * 60)
		view.sync({ started = 1000, claimed = { 1 } })
		t.expect(view.root.Gift12 ~= nil, "all 12 gifts")
		t.expect(view.root.Gift1.LayoutOrder < view.root.Gift12.LayoutOrder, "unlock order")
		local four = view.root.Gift4 -- opens at 7m: 2:00 left five minutes in
		t.expect(string.find(four.Foot.Text, "7m") and string.find(four.Foot.Text, "2:00"))
		s.now += 60
		view.tick()
		t.expect(string.find(four.Foot.Text, "1:00") ~= nil, "the countdown ticks down")
		t.expect(view.root.Gift1.Foot.Text == "Claimed" and view.root.Gift3.Foot.Text == "Claim")
		t.expect(view.root.Size.X.Scale == 1 and four.Size.X.Scale == 1, "safe-area width")
	end)
	t.test("the claimable row pulses only under motion and claims once a tap", function()
		local view, s = rig(1000 + 5 * 60)
		view.sync({ started = 1000, claimed = { 1 } })
		view.tick()
		view.tick()
		t.expect(s.pulses > 0, "motion on: the ready row pulses")
		s.taps.Gift2()
		s.taps.Gift2()
		s.taps.Gift4() -- locked rows never claim
		t.expect(#s.claimed == 1 and s.claimed[1] == 2, "one claim per ready tap")
		s.motion, s.pulses = false, 0 -- Effects: Lite
		view.tick()
		view.tick()
		t.expect(s.pulses == 0, "Lite: a static highlight, never a pulse")
		t.expect(view.root.Gift2.Foot.Text == "Claim", "still marked claimable")
	end)
end
