-- GroupCard (#1211), under the Lune roblox fake: Join for a stranger, Claim for a member, and
-- Claimed (out of reach) for a paid save; every state reads on its fill.
local roblox = require("@lune/roblox")
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local GroupCard = require("../templates/simulator/src/client/ui/GroupCard")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = CodeDesk.TEXT

local function rig(member: boolean?, claimed: boolean?)
	local s = { drops = 0, claimed = claimed == true }
	local function nop(): any
		s.drops += 1
	end
	local motion = { enabled = nop, scale = function() end, tween = function() end }
	function motion.press()
		return nop
	end
	s.card = GroupCard.new({ rbx = roblox, theme = Theme, motion = motion, phone = true }, {
		desk = CodeDesk,
		icons = Icons,
		prize = { currency = "Gems", amount = 25 },
		member = function()
			return member
		end,
		claimed = function()
			return s.claimed
		end,
		spawn = function(fn)
			fn()
		end,
	})
	s.drops = 0
	return s, s.card.frame
end

return function(t)
	t.test("a stranger sees Join and the prize; a member sees Claim", function()
		local _, frame = rig(false)
		t.expect(frame.Go.Text == TEXT.join and frame.Title.Text == TEXT.group)
		t.expect(frame.Line.Text == string.format(TEXT.groupBody, "+25 Gems"))
		local _, lookupFailed = rig(nil)
		t.expect(lookupFailed.Go.Text == TEXT.join, "an unknown membership offers Join")
		local _, mine = rig(true)
		t.expect(mine.Go.Text == TEXT.claim and mine.Go.Selectable)
	end)

	t.test("a paid save reads Claimed, out of reach, and refresh follows the attribute", function()
		local _, paid = rig(true, true)
		t.expect(paid.Go.Text == TEXT.claimed and not paid.Go.Selectable and not paid.Go.Active)
		t.expect(paid.Line.Text == TEXT.joined)
		local s, frame = rig(true)
		s.claimed = true
		s.card.refresh()
		t.expect(frame.Go.Text == TEXT.claimed)
	end)

	t.test("every state reads on its fill, 44 pt and 14 pt floors, the press dropped", function()
		for state, fill in GroupCard.LOOK do
			local ink = Theme.textOn(Theme.base, fill)
			t.expect(Theme.contrast(ink, (Theme.base :: any)[fill]) >= 4.5, state)
			t.expect(type((TEXT :: any)[state]) == "string", `{state} has a line`)
		end
		local s, frame = rig(false)
		t.expect(frame.Go:FindFirstChildOfClass("UISizeConstraint").MinSize.Y >= 44)
		for _, name in { "Title", "Line", "Go" } do
			t.expect(frame[name].TextSize >= 14 and not frame[name].TextScaled, name)
		end
		s.card.destroy()
		t.expect(s.drops == 1, "the press")
	end)
end
