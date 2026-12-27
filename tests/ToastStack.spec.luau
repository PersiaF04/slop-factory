-- ToastStack (#1202): the toast stack's pure rules — priority, one toast per kind, repeated
-- text once, at most MAX shown, and a tap's dismissal that a countdown tick cannot undo.
local ToastStack = require("../templates/simulator/src/shared/ToastStack")

local ORDER = { "reveal", "pull", "spin", "daily", "event" }

local function kinds(stack: any): string
	local out = {}
	for _, toast in ToastStack.visible(stack) do
		table.insert(out, toast.kind)
	end
	return table.concat(out, ",")
end

return function(t)
	t.test("toasts rank by kind, at most MAX, one per kind", function()
		local stack = ToastStack.new(ORDER)
		t.expect(ToastStack.post(stack, "event", "Gust Hour 4:59"), "a new toast changes")
		ToastStack.post(stack, "daily", "Daily: +50", nil, true)
		ToastStack.post(stack, "pull", "Ana pulled a Legendary!", "#ffd43b", true)
		t.expect(kinds(stack) == "pull,daily,event", "the most urgent first")
		ToastStack.post(stack, "reveal", "Epic: Gale Fox", "#9b7bff", true)
		t.expect(kinds(stack) == "reveal,pull,daily", "the fourth waits below MAX")
		t.expect(ToastStack.MAX == 3)
		ToastStack.post(stack, "pull", "Bo pulled a Mythic!", "#ff6fae", true)
		local shown = ToastStack.visible(stack)
		t.expect(
			shown[2].text == "Bo pulled a Mythic!" and shown[2].colour == "#ff6fae",
			"replaced"
		)
		t.expect(
			not ToastStack.post(stack, "pull", "Bo pulled a Mythic!", "#ff6fae"),
			"same: no change"
		)
		t.expect(ToastStack.post(stack, "reveal", nil), "a clear changes")
		t.expect(not ToastStack.post(stack, "reveal", nil), "clearing nothing does not")
		t.expect(kinds(stack) == "pull,daily,event", "the waiting toast moves up")
	end)

	t.test("repeated text shows once, on the higher kind", function()
		local stack = ToastStack.new(ORDER)
		ToastStack.post(stack, "daily", "+50 Breeze", nil, true)
		ToastStack.post(stack, "spin", "+50 Breeze", nil, true)
		t.expect(kinds(stack) == "spin", "one card for one message")
	end)

	t.test("a dismissal holds through ticks and lifts on a fresh toast or a clear", function()
		local stack = ToastStack.new(ORDER)
		ToastStack.post(stack, "event", "Gust Hour 4:59")
		ToastStack.post(stack, "spin", "Spin: +3 Gems", nil, true)
		t.expect(ToastStack.dismiss(stack, "event"), "it was showing")
		t.expect(not ToastStack.dismiss(stack, "event"), "already hidden")
		ToastStack.post(stack, "event", "Gust Hour 4:58")
		t.expect(kinds(stack) == "spin", "a countdown tick stays dismissed")
		t.expect(ToastStack.post(stack, "event", "Gust Hour 4:58", nil, true), "the same text back")
		ToastStack.dismiss(stack, "event")
		ToastStack.post(stack, "event", "Gust Hour is over!", nil, true)
		t.expect(kinds(stack) == "spin,event", "a fresh timed toast comes back")
		ToastStack.dismiss(stack, "event")
		ToastStack.post(stack, "event", nil)
		ToastStack.post(stack, "event", "Gust Hour 9:59")
		t.expect(kinds(stack) == "spin,event", "a clear lifts it")
		t.expect(not ToastStack.dismiss(stack, "reveal"), "nothing to dismiss")
		ToastStack.post(stack, "reveal", "?")
		t.expect(kinds(stack) == "reveal,spin,event", "a stale tap hides nothing later")
		t.expect(not pcall(ToastStack.post, stack, "nope", "x"), "unknown kinds fail loudly")
	end)
end
