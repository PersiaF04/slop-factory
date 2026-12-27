-- Toasts (#1202): the toast stack's pooled paper cards. Posts restyle the pool (never build),
-- the top card reads and the waiting ones peek behind it, a tap dismisses the top, a timed
-- toast's end clears it only while it still shows, and stop() lets go of every connection.
local roblox = require("@lune/roblox")
local Toasts = require("../templates/simulator/src/client/ui/Toasts")
local ToastStack = require("../templates/simulator/src/shared/ToastStack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function noop() end
local motion = {
	tween = function(o: any, _, goal: any)
		for k, v in goal do
			o[k] = v
		end
		return nil
	end,
	scale = noop,
}

return function(t)
	t.test("posts restyle the pooled deck; the top reads and the rest peek", function()
		local root = roblox.Instance.new("Frame")
		local taps, off = {}, 0
		local env = {
			rbx = roblox,
			theme = Theme,
			motion = motion,
			stack = ToastStack,
			bind = function(b: any, fn: any)
				taps[b.Name] = fn
				return function()
					off += 1
				end
			end,
		}
		local toasts = Toasts.new(env, root, { "reveal", "pull", "daily", "event" })
		local built = #root:GetDescendants()
		t.expect(#root:GetChildren() == Toasts.POOL, "the pool is built once")
		toasts.post("event", "Gust Hour 4:59")
		toasts.post("pull", "Ana pulled a Legendary!", "#ffd43b", true)
		local function card(text: string): any
			for _, c in root:GetChildren() do
				if c.Visible and c.Face.Text.Text == text then
					return c
				end
			end
			return nil
		end
		local top, back = card("Ana pulled a Legendary!"), card("Gust Hour 4:59")
		t.expect(top and back, "both toasts drawn")
		t.expect(top.ZIndex > back.ZIndex and top.Face.Text.TextTransparency == 0, "pull on top")
		t.expect(back.Face.Text.TextTransparency == 1, "the waiting card peeks, unread")
		t.expect(back.Position.Y.Offset == Toasts.PEEK and back.Depth.Scale < 1, "a step back")
		t.expect(top.Face.Tab.BackgroundColor3:ToHex():lower() == "ffd43b", "its colour on the tab")
		toasts.post("event", "Gust Hour 4:58")
		t.expect(back.Face.Text.Text == "Gust Hour 4:58", "a tick updates in place")
		toasts.post("reveal", "Epic: Gale Fox", nil, true)
		toasts.post("daily", "Daily: +50", nil, true)
		local shown = 0
		for _, c in root:GetChildren() do
			shown += if c.Visible then 1 else 0
		end
		t.expect(shown == ToastStack.MAX, "at most MAX on screen")
		taps[card("Daily: +50").Name]() -- a tap on a waiting card does nothing
		t.expect(card("Daily: +50") and not card("Gust Hour 4:58"), "only the top dismisses")
		taps[card("Epic: Gale Fox").Name]()
		t.expect(not card("Epic: Gale Fox") and card("Gust Hour 4:58"), "dismissed; all move up")
		toasts.post("reveal", "Rare: Puff", nil, true)
		t.expect(card("Rare: Puff") and not card("Gust Hour 4:58"), "a fresh toast is back on top")
		toasts.expire("reveal", "Epic: Gale Fox")
		t.expect(card("Rare: Puff"), "a stale expiry leaves the newer toast")
		toasts.expire("reveal", "Rare: Puff")
		t.expect(not card("Rare: Puff") and card("Gust Hour 4:58"), "expired")
		t.expect(#root:GetDescendants() == built, "posting never builds instances")
		toasts.stop()
		t.expect(off == Toasts.POOL, "stop() disconnects every tap")
	end)
end
