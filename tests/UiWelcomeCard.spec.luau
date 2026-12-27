-- WelcomeCard (#1187) under the Lune roblox fake: built hidden on the paper panel, played
-- live (count, seal, x2 count, button) and gated (settled at once), one claim per card, and
-- the server's paid folding it with coins.
local roblox = require("@lune/roblox")
local Card = require("../templates/simulator/src/client/ui/WelcomeCard")
local Parts = require("../templates/simulator/src/client/ui/WelcomeParts")
local PaperPanel = require("../templates/simulator/src/client/ui/PaperPanel")
local W = require("../templates/simulator/src/shared/WelcomeBack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(live: boolean)
	local r = { queue = {}, sets = {}, coins = 0, tap = nil :: any }
	local function scaleOf(gui: any)
		local s = gui:FindFirstChild("MotionScale") or roblox.Instance.new("UIScale")
		s.Name, s.Parent = "MotionScale", gui
		return s
	end
	local motion = {
		enabled = function()
			return live
		end,
		tween = function(inst: any, _: string, goal: any)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scaleOf = scaleOf,
		open = function() end,
		close = function(_, done: () -> ())
			done()
		end,
		press = function()
			return function() end
		end,
	}
	r.card = Card.new({
		rbx = roblox,
		motion = motion,
		fx = {
			centre = function() end,
			coins = function()
				r.coins += 1
			end,
		},
		delay = function(_, fn)
			table.insert(r.queue, fn)
		end,
		connect = function(_, fn)
			r.tap = fn
			return nil
		end,
		panel = function(title)
			local env = { rbx = roblox, theme = Theme, close = "X", phone = true }
			return PaperPanel.new(env, { title = title })
		end,
		counter = function()
			local set = function(v, up)
				table.insert(r.sets, { v, up == true })
			end
			return { frame = roblox.Instance.new("Frame"), set = set }
		end,
		parts = Parts.new({ rbx = roblox, theme = Theme, phone = true }),
	}, { theme = Theme, rules = W })
	function r.run()
		while #r.queue > 0 do
			table.remove(r.queue, 1)()
		end
	end
	return r
end

return function(t)
	t.test("live x2: hidden until played, 0, the pay, the seal, then the double", function()
		local r = rig(true)
		t.expect(not r.card.root.Visible and not r.card.root:FindFirstChild("Close", true).Visible)
		r.card.play(W.plan(400, 7200, true, "Double Breeze"), function() end)
		local stamp = r.card.root:FindFirstChild("Stamp", true)
		t.expect(not stamp.Visible and r.card.button.MotionScale.Scale == 0)
		r.run()
		t.expect(stamp.Visible and r.card.button.MotionScale.Scale == 1)
		t.expect(r.sets[1][1] == 0 and r.sets[2][1] == 400 and r.sets[2][2] and r.sets[3][1] == 800)
	end)

	t.test("gated: the settled total and the seal at once, no beats", function()
		local r = rig(false)
		r.card.play(W.plan(400, 7200, true, "Double Breeze"), function() end)
		t.expect(#r.sets == 1 and r.sets[1][1] == 800 and not r.sets[1][2] and #r.queue == 0)
		t.expect(r.card.root:FindFirstChild("Stamp", true).Visible)
	end)

	t.test("one claim per card; paid flies coins and folds it, once", function()
		local r, asks = rig(true), 0
		r.card.play(W.plan(400, 120, false, nil), function()
			asks += 1
		end)
		r.tap()
		r.tap()
		t.expect(r.card.root.Visible, "open until the server answers")
		r.card.paid(roblox.Vector2.new(10, 10))
		r.card.paid(nil)
		t.expect(asks == 1 and not r.card.root.Visible and r.coins == 1, `{asks} {r.coins}`)
	end)

	t.test("a claim the server never answers folds the card after the wait", function()
		local r = rig(true)
		r.card.play(W.plan(400, 120, false, nil), function() end)
		r.tap()
		r.run()
		t.expect(not r.card.root.Visible and r.coins == 0)
	end)

	t.test("returning players see their daily streak and a >=44 pt claim button", function()
		local r = rig(false)
		r.card.play(W.plan(400, 3600, false, nil, { day = 2, rewardText = "500" }), function() end)
		local streak = r.card.root:FindFirstChild("Streak", true)
		t.expect(streak and streak.Visible and streak.Text == "Day 2 streak · +500 ready")
		local size = r.card.button:FindFirstChildOfClass("UISizeConstraint")
		t.expect(size and size.MinSize.X >= 44 and size.MinSize.Y >= 44, "44 pt touch floor")
		r.card.play(W.plan(400, 3600, false, nil), function() end)
		t.expect(not streak.Visible, "hidden when there is no streak")
	end)
end
