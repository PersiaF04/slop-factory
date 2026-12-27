-- GroupCard (#1211), under the Lune roblox fake: Join for a stranger, Claim for a member, and
-- Claimed (out of reach) for a paid save. Join opens the prompt, then Claim asks the server:
-- paid is Claimed with confetti, not a member goes back to Join.
local roblox = require("@lune/roblox")
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local GroupCard = require("../templates/simulator/src/client/ui/GroupCard")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = CodeDesk.TEXT

local function rig(member: boolean?, claimed: boolean?, replies: { any }?)
	local s = { drops = 0, claimed = claimed == true, joins = 0, claims = 0, coins = 0 }
	local function nop(): any
		s.drops += 1
	end
	local motion = { enabled = nop, scale = function() end, tween = function() end }
	function motion.press()
		return nop
	end
	local fx = { centre = function() end }
	function fx.coins(_, _, opts)
		s.coins += opts.count
		opts.done()
	end
	local env = { rbx = roblox, theme = Theme, motion = motion, fx = fx, phone = true }
	s.card = GroupCard.new(env, {
		desk = CodeDesk,
		bind = function(_, _, fn)
			s.tap = fn
			return nop
		end,
		claim = function()
			s.claims += 1
			local reply = table.remove(replies or {}, 1)
			return if reply == "error" then nil else reply
		end,
		join = function()
			s.joins += 1
		end,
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
		t.expect(s.drops == 2, "the press and the tap")
	end)

	t.test("join, then claim: the server pays once and the card reads Claimed", function()
		local s, frame =
			rig(false, false, { { kind = "notMember" }, { ok = true, kind = "joined" } })
		s.tap()
		t.expect(s.joins == 1 and s.claims == 0 and frame.Go.Text == TEXT.claim, "join first")
		s.tap()
		t.expect(frame.Line.Text == TEXT.notMember and frame.Go.Text == TEXT.join, "not yet")
		s.tap()
		s.tap()
		t.expect(s.joins == 2 and s.claims == 2 and s.coins == GroupCard.CONFETTI, "paid")
		t.expect(frame.Go.Text == TEXT.claimed and frame.Line.Text == TEXT.joined)
		s.tap()
		t.expect(s.claims == 2, "a paid card never asks again")
	end)

	t.test("a busy or failed claim keeps Claim and says why; a stale save reads Claimed", function()
		local s, frame = rig(true, false, { { kind = "busy" }, "error", { kind = "claimed" } })
		s.tap()
		t.expect(frame.Line.Text == TEXT.busy and frame.Go.Text == TEXT.claim)
		s.tap() -- the invoke errored
		t.expect(frame.Line.Text == TEXT.oops and frame.Go.Text == TEXT.claim)
		s.tap()
		t.expect(frame.Go.Text == TEXT.claimed and s.coins == 0, "already paid: no confetti")
	end)
end
