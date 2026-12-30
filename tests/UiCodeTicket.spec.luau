-- CodeTicket (#1211), under the Lune roblox fake: Redeem or Enter sends the tidy code once, the
-- verdict stamps the ticket (Redeemed with confetti, or Void), and an empty box never sends.
local roblox = require("@lune/roblox")
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local CodeTicket = require("../templates/simulator/src/client/ui/CodeTicket")
local Config = require("../games/kite-rush/Config")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(reply: any)
	local s = { sent = {}, on = {}, drops = 0, coins = 0, opened = 0 }
	local function nop(): any
		s.drops += 1
	end
	local motion = { enabled = nop, scale = function() end, tween = function() end }
	function motion.press()
		return nop
	end
	function motion.open()
		s.opened += 1
	end
	function motion.spring()
		return { snap = nop, set = nop, stop = nop }
	end
	local fx = { centre = function() end }
	function fx.coins(_, _, opts)
		s.coins += opts.count
		opts.done()
	end
	local env = { rbx = roblox, theme = Theme, motion = motion, fx = fx, phone = true }
	s.ticket = CodeTicket.new(env, {
		desk = CodeDesk,
		config = Config,
		icons = Icons,
		bind = function(_, signal, fn)
			s.on[signal] = fn
			return nop
		end,
		redeem = function(code)
			table.insert(s.sent, code)
			return reply
		end,
		redeemed = nop,
		spawn = function(fn)
			fn()
		end,
	})
	s.drops = 0
	return s, s.ticket.frame
end

return function(t)
	t.test("a paid code is sent tidy, once, and the line names the prize", function()
		local paid = { ok = true, kind = "ok", reward = { currency = "Breeze", amount = 250 } }
		local s, frame = rig(paid)
		s.ticket.box.Text = " lift off "
		s.on.Text()
		t.expect(s.ticket.box.Text == "LIFTOFF", "the box tidies as you type")
		s.on.Activated()
		t.expect(#s.sent == 1 and s.sent[1] == "LIFTOFF", "the tidy code, once")
		t.expect(frame.Line.Text == `{CodeDesk.TEXT.ok} +250 Breeze` and s.ticket.box.Text == "")
		t.expect(
			frame.Stamp.Visible and frame.Stamp.Text == CodeDesk.TEXT.stampOk and s.opened == 1
		)
		local green = roblox.Color3.fromHex(CodeTicket.ink(Theme, "buy"))
		t.expect(frame.Stamp.TextColor3 == green and s.coins == CodeTicket.CONFETTI, "confetti")
	end)

	t.test("a refusal keeps the code; empty never sends; only Enter submits", function()
		local s, frame = rig({ ok = false, kind = "used" })
		s.on.Activated()
		t.expect(#s.sent == 0 and frame.Line.Text == CodeDesk.TEXT.hint, "empty: a hint")
		s.ticket.box.Text = "LIFTOFF"
		s.on.FocusLost(false)
		t.expect(#s.sent == 0, "leaving the box is not a submit")
		s.on.FocusLost(true)
		t.expect(#s.sent == 1 and frame.Line.Text == CodeDesk.TEXT.used and s.coins == 0)
		t.expect(frame.Stamp.Text == CodeDesk.TEXT.stampNo and frame.Stamp.Visible)
		for _, tone in { "buy", "close" } do -- large stamp type: 3:1 on the ticket's paper
			t.expect(Theme.contrast(CodeTicket.ink(Theme, tone), Theme.base.paper) >= 3, tone)
		end
		t.expect(s.ticket.box.Text == "LIFTOFF", "kept, to fix a typo")
		local down = rig(nil) -- the invoke errored: try again, never a crash
		down.ticket.box.Text = "X"
		down.on.Activated()
		t.expect(down.ticket.frame.Line.Text == CodeDesk.TEXT.oops)
	end)

	t.test("touch, type and teardown: 44 pt Redeem, 14 pt floors, every bind dropped", function()
		local s, frame = rig(nil)
		t.expect(frame.Redeem:FindFirstChildOfClass("UISizeConstraint").MinSize.Y >= 44)
		for _, name in { "Box", "Redeem", "Line", "Stamp" } do
			t.expect(frame[name].TextSize >= 14 and not frame[name].TextScaled, name)
		end
		s.ticket.destroy()
		t.expect(s.drops == 5, "press, three binds and the shake") -- and the frame is gone
	end)
end
