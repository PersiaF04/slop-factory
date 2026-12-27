-- GoalCards (#1178): the Goals board pools its cards. A render restyles them in order, hides
-- the unused ones and fills the session note, and it never builds instances after the first.
local roblox = require("@lune/roblox")
local GoalCards = require("../templates/simulator/src/client/ui/GoalCards")
local GoalIcons = require("../templates/simulator/src/shared/GoalIcons")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local function noop() end
local motion = {
	enabled = function()
		return false
	end,
	spring = function(_, onValue: any)
		return { set = onValue, snap = onValue, stop = noop }
	end,
	scale = noop,
	tween = noop,
	press = function()
		return noop
	end,
}

return function(t)
	t.test("the board pools its cards, shows the list in order and notes the session", function()
		local board = GoalCards.new({ rbx = roblox, theme = Theme, motion = motion }, {
			text = Rules.GOAL_TEXT,
			icons = GoalIcons,
			bind = function()
				return noop
			end,
			onGo = noop,
		})
		local frame = board.frame
		local built = #frame:GetDescendants()
		t.expect(frame.Next.Text == Rules.GOAL_TEXT.next, "the Next up heading")
		t.expect(frame.SessionHeading.Text == Rules.GOAL_TEXT.session, "the session heading")
		local list = {
			{ id = "egg:1", kind = "egg", text = "Hatch", fill = 1, state = "ready" },
			{ id = "zone:sky", kind = "zone", text = "Unlock Sky", fill = 0.3, state = "open" },
		}
		board.render(list, { "+12 Breeze", "3 pets hatched" }, 0)
		t.expect(frame.Goal1.Visible and frame.Goal1.Face.Title.Text == "Hatch", "ready on top")
		t.expect(frame.Goal2.Visible and not frame.Goal3.Visible, "unused cards hide")
		t.expect(frame.Session.Text == "+12 Breeze\n3 pets hatched" and frame.Session.Visible)
		board.render({}, {}, 1)
		t.expect(not frame.Goal1.Visible and not frame.Session.Visible, "an empty board")
		t.expect(#frame:GetDescendants() == built, "render never builds instances")
		t.expect(#frame:GetChildren() == GoalCards.SLOTS + 4, "layout, 2 headings, note, cards")
		board.stop()
	end)
end
