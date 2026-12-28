-- The Go reply toast (#1756 U1): ok folds the pill; a refusal names MinigameSession.TEXT[why].
-- `closed` ticks its opensIn countdown and shows the Notify RSVP chip inside the pill, `locked`
-- names the zone from Config, `cooldown` counts its seconds; plain reasons fold after their
-- hold; an unknown why hides. Each reason leads with its medallion, and the toast pops in.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Session = require("../templates/simulator/src/shared/MinigameSession")

local function rig(withNotify: boolean?)
	local layer, clock, fired, taps, icons = roblox.Instance.new("Frame"), 1000, {}, {}, {}
	local api = require("../templates/simulator/src/client/ui/GoReply").mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		phone = true,
		Fit = { apply = function() end },
		slot = {},
		layer = layer,
		text = Session.TEXT,
		opensIn = Session.opensIn,
		zone = function(id: any)
			return ({ peak = "Storm Peak" })[id] or tostring(id)
		end,
		now = function()
			return clock
		end,
		icon = function(name: string)
			table.insert(icons, name)
			return roblox.Instance.new("Frame")
		end,
		motion = {
			scale = function(_, name: string)
				table.insert(fired, `scale:{name}`)
			end,
		},
		tap = function(button: any, fn: any)
			taps[button.Name] = fn
		end,
		-- The board's RSVP event: published only in the withNotify rig.
		eventId = function()
			return if withNotify then "evt-1" else nil
		end,
		notify = function()
			table.insert(fired, "notify")
		end,
	})
	local root = layer.GoReply
	local notify = root:FindFirstChild("Notify", true)
	local line = root:FindFirstChild("Line", true)
	return {
		api = api,
		taps = taps,
		fired = fired,
		icons = icons,
		root = root,
		notify = notify,
		line = line,
		clock = function()
			return clock
		end,
		advance = function(secs: number)
			clock += secs
		end,
		shown = function()
			return root.Visible, notify.Visible, line.Text
		end,
	}
end

return function(t)
	t.test("cooldown counts its seconds down, leads with a clock, and folds at zero", function()
		local m = rig()
		m.api.render({ ok = false, id = "dune", why = "cooldown", left = 4 })
		local shown, _, text = m.shown()
		t.expect(shown and text == `{Session.TEXT.cooldown} · 0:04`, text)
		t.expect(m.icons[1] == "clock", "a wait leads with the clock medallion")
		t.expect(m.fired[1] == "scale:open", "the toast pops in")
		m.advance(2)
		m.api.tick()
		t.expect(m.shown() and select(3, m.shown()) == `{Session.TEXT.cooldown} · 0:02`)
		m.advance(3)
		m.api.tick()
		t.expect(not m.shown(), "folded when the countdown ends")
	end)

	t.test("closed ticks opensIn and the chip inside the pill RSVPs; ok folds it", function()
		local m = rig(true)
		m.api.render({ ok = false, id = "dune", why = "closed", left = 192 })
		local shown, notifyShown, text = m.shown()
		t.expect(shown and notifyShown and text == `Opens in 3:12 · {Session.TEXT.closed}`, text)
		t.expect(m.notify.Parent.Parent == m.root, "the chip rides inside the pill")
		m.taps.Notify()
		t.expect(m.fired[2] == "notify", "the chip runs the board's RSVP")
		m.advance(1)
		m.api.tick()
		t.expect(select(3, m.shown()) == `Opens in 3:11 · {Session.TEXT.closed}`)
		m.api.render({ ok = true, id = "dune" })
		t.expect(not m.shown(), "ok folds the toast")
	end)

	t.test("closed hides the chip when the board published no event", function()
		local m = rig()
		m.api.render({ ok = false, id = "dune", why = "closed", left = 60 })
		local shown, notifyShown, text = m.shown()
		t.expect(
			shown and not notifyShown and text == `Opens in 1:00 · {Session.TEXT.closed}`,
			text
		)
	end)

	t.test("locked names the zone; a plain reason folds after its hold", function()
		local m = rig()
		m.api.render({ ok = false, id = "dive", why = "locked", unlock = "peak" })
		t.expect(select(3, m.shown()) == "Unlock Storm Peak first", (select(3, m.shown())))
		t.expect(m.icons[1] == "padlock", "a zone wait leads with the padlock")
		m.advance(5)
		m.api.tick()
		t.expect(not m.shown(), "a held reason folds after five seconds")
		m.api.render({ ok = false, id = "dive", why = "nopad" })
		local shown, notifyShown, text = m.shown()
		t.expect(shown and not notifyShown and text == Session.TEXT.nopad, text)
		t.expect(m.icons[2] == "hammer", "a pad still building leads with the mallet")
	end)

	t.test("the line is the heading face in ink at the pill's height", function()
		local m = rig()
		m.api.render({ ok = false, id = "dune", why = "nopad" })
		t.expect(m.line.TextScaled, "the line scales to its box")
		t.expect(
			m.line.FontFace == Theme.font("heading", roblox.Font, roblox.Enum),
			"the line is the thick heading face"
		)
	end)

	t.test("an unknown or missing why hides the toast", function()
		local m = rig()
		m.api.render({ ok = false, why = "mystery" })
		t.expect(not m.shown(), "unknown why")
		m.api.render({ ok = false, why = "nopad" })
		m.api.render(nil)
		t.expect(not m.shown(), "a nil answer folds too")
	end)
end
