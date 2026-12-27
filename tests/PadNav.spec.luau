-- shared/PadNav (#1195): gamepad navigation's entry button, open card, restore and prompts.
local fs = require("@lune/fs")
local PadNav = require("../templates/simulator/src/shared/PadNav")

return function(t)
	t.test("prompts and auto-selection follow only a gamepad", function()
		t.expect(PadNav.pad("Gamepad"), "a gamepad")
		t.expect(not PadNav.pad("Touch") and not PadNav.pad("KeyboardAndMouse"), "touch, keys")
	end)

	t.test("every prompt names a string-table word and a gamepad button", function()
		for _, p in PadNav.PROMPTS do
			t.expect(type(PadNav.TEXT[p.text]) == "string", p.text)
			t.expect(string.sub(p.key, 1, 6) == "Button", p.key)
		end
		t.expect(PadNav.PROMPTS[2].key == PadNav.BACK.pad, "the Back prompt is the Back button")
	end)

	t.test("the open card is the one shown, ties resolve the same way", function()
		t.expect(PadNav.open({ shop = false, pets = true }) == "pets")
		t.expect(PadNav.open({ shop = false, pets = false }) == nil, "none open")
		t.expect(PadNav.open({}) == nil)
		t.expect(PadNav.open({ shop = true, pets = true }) == "pets", "alphabetical")
	end)

	t.test("an opened card selects its top-left button, Close last", function()
		t.expect(PadNav.entry({}) == nil, "no buttons")
		local boxes = {
			{ x = 300, y = 10, close = true },
			{ x = 200, y = 100 },
			{ x = 40, y = 104 }, -- same row as the one before, further left
			{ x = 10, y = 300 },
		}
		t.expect(PadNav.entry(boxes) == 3, "top row, leftmost")
		t.expect(PadNav.entry({ boxes[1] }) == 1, "Close when it is all there is")
		t.expect(PadNav.entry({ boxes[1], boxes[4] }) == 2, "anything before Close")
		t.expect(
			PadNav.entry({ { x = 50, y = 0 }, { x = 0, y = 9 } }) == 1,
			"past ROW is a new row"
		)
	end)

	t.test("closing goes back to the HUD button only while it shows", function()
		local hud = {}
		t.expect(PadNav.restore(hud, true) == hud)
		t.expect(PadNav.restore(hud, false) == nil, "hidden, so nowhere")
		t.expect(PadNav.restore(nil, true) == nil, "none was selected")
	end)

	t.test("the ring pops in, and reduced motion draws it still", function()
		local from, to = PadNav.ring(false)
		t.expect(from == PadNav.RING.pop and to == PadNav.RING.thick and from > to)
		from, to = PadNav.ring(true)
		t.expect(from == to and to == PadNav.RING.thick)
		t.expect(table.find(PadNav.EVENTS, "open") and table.find(PadNav.EVENTS, "back"))
	end)

	t.test("the client mounts PadNav: one ring, card groups, and B only through Actions", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(client, "require(script.ui.PadNav).mount(env, roots, remotes)", 1, true)
		)
		local view = fs.readFile("templates/simulator/src/client/ui/PadNav.luau")
		for _, needle in
			{ "SelectionImageObject", "SelectionGroup", "Actions.bind", "Actions.unbind" }
		do
			t.expect(string.find(view, needle, 1, true), needle)
		end
		t.expect(not string.find(view, "RenderStepped", 1, true), "no per-frame work")
		local tag = fs.readFile("templates/simulator/src/client/ui/PadPrompts.luau")
		t.expect(string.find(view, "PadPrompts", 1, true), "PadNav pins the prompt tag")
		for _, needle in
			{ "PreferredInput", "GetImageForKeyCode", "Rules.TEXT[p.text]", "MinTextSize = 14" }
		do
			t.expect(string.find(tag, needle, 1, true), needle)
		end
	end)
end
