-- The codes panel's redeemed list (#1756): a pasted code tidies in the box and submits once,
-- a refused attempt shakes the box side to side (a paid one only pulses), the stub strip
-- shows one stub per paid code, deduped, newest first, inside the card's list, and keeps
-- 14 pt text and the 44 pt Redeem floor. Under the Lune roblox fake.
local roblox = require("@lune/roblox")
local CodeDesk = require("../templates/simulator/src/shared/CodeDesk")
local CodeStubs = require("../templates/simulator/src/client/ui/CodeStubs")
local CodeTicket = require("../templates/simulator/src/client/ui/CodeTicket")
local Config = require("../games/kite-rush/Config")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(reply: any)
	local s = { sent = {}, kicks = {}, on = {} }
	local function nop() end
	local motion = { enabled = nop, scale = nop, tween = nop, open = nop }
	function motion.press()
		return nop
	end
	function motion.spring(_, onValue: (number) -> ())
		return {
			snap = function(x: number)
				if x ~= 0 then
					table.insert(s.kicks, x)
				end
				onValue(x)
			end,
			set = onValue,
			stop = nop,
		}
	end
	local fx = {
		centre = nop,
		coins = function(_, _, o: any)
			o.done()
		end,
	}
	local env = { rbx = roblox, theme = Theme, motion = motion, fx = fx, phone = true }
	s.stubs = CodeStubs.new(env, { desk = CodeDesk })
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
		redeemed = s.stubs.add,
		spawn = function(fn)
			fn()
		end,
	})
	return s
end

local function chips(stubs: any): { any }
	local out = {}
	for _, c in stubs.frame.Row:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(out, c)
		end
	end
	return out
end

return function(t)
	t.test("a pasted code tidies in the box and redeems once", function()
		local s = rig({ ok = true, kind = "ok", code = "KITE-DAY2025" })
		s.ticket.box.Text = "  kite-day\n2025!! " -- paste lands with whitespace and all
		s.on.Text()
		t.expect(s.ticket.box.Text == "KITE-DAY2025", "the box tidies pasted text")
		s.on.Activated()
		t.expect(#s.sent == 1 and s.sent[1] == "KITE-DAY2025", "the tidy code, once")
	end)

	t.test("a refused attempt shakes the box; a paid one never does", function()
		local no = rig({ ok = false, kind = "unknown" })
		no.ticket.box.Text = "NOPE"
		no.on.Activated()
		t.expect(#no.kicks == 1 and no.kicks[1] == CodeTicket.SHAKE.kick, "the fail shake")
		t.expect(no.ticket.box.Position.X.Offset == 0, "and the spring rests it back")
		local yes = rig({ ok = true, kind = "ok", code = "YAY" })
		yes.ticket.box.Text = "YAY"
		yes.on.Activated()
		t.expect(#yes.kicks == 0, "success pulses instead")
	end)

	t.test("the stub strip shows and dedupes paid codes, newest first", function()
		local s = rig({ ok = true, kind = "ok", code = "ALPHA" })
		t.expect(not s.stubs.frame.Visible, "hidden until a code pays")
		s.ticket.box.Text = "ALPHA"
		s.on.Activated()
		t.expect(s.stubs.frame.Visible, "the strip shows on the first code")
		local row = chips(s.stubs)
		t.expect(#row == 1 and row[1].Text == "ALPHA", "one stub names the code")
		s.ticket.box.Text = "ALPHA"
		s.on.Activated()
		t.expect(#chips(s.stubs) == 1, "a repeat never doubles the stub")
		s.ticket.box.Text = "BETA"
		s.on.Activated()
		row = chips(s.stubs)
		t.expect(#row == 2 and row[2].LayoutOrder < row[1].LayoutOrder, "newest first")
	end)

	t.test("the strip fits the card: 14 pt text, the 44 pt Redeem floor", function()
		local s = rig({ ok = true, kind = "ok" })
		s.ticket.box.Text = "A"
		s.on.Activated()
		local stub = s.stubs.frame
		t.expect(stub.Size.X.Scale == 1, "full width inside the card's list")
		t.expect(stub.Size.Y.Offset == CodeStubs.HEIGHT, "one fixed stub height")
		t.expect(stub.Title.TextSize >= 14 and chips(s.stubs)[1].TextSize >= 14, "14 pt")
		local go = s.ticket.frame.Redeem:FindFirstChildOfClass("UISizeConstraint")
		t.expect(go.MinSize.Y >= 44, "the 44 pt Redeem floor")
	end)
end
