local Cues = require("../packages/framework/src/Cues")

return function(t)
	t.test("dots mark menus with something new or claimable", function()
		local dot = Cues.dot("index:new", "menu:index")
		t.expect(dot.kind == "dot" and dot.on == "menu:index")
		local pulse = Cues.upgrade("menu:shop")
		t.expect(pulse.kind == "pulse" and pulse.id == "upgrade:menu:shop")
	end)

	t.test("acted-on cues clear and never return for that id", function()
		local state = Cues.new()
		local dot = Cues.dot("daily:1", "menu:daily")
		t.expect(#Cues.visible(state, { dot }) == 1)
		Cues.act(state, "daily:1")
		t.expect(#Cues.visible(state, { dot }) == 0)
	end)

	t.test("never more than MAX_VISIBLE cues at once, priority first", function()
		local state = Cues.new()
		local cues = {
			Cues.dot("a", "m:1"),
			Cues.dot("b", "m:2"),
			Cues.dot("c", "m:3"),
			Cues.upgrade("m:4"),
		}
		local shown = Cues.visible(state, cues)
		t.expect(#shown == 3 and shown[1].kind == "pulse", "the upgrade pulse outranks dots")
	end)

	t.test("the nudge waits for quiet seconds and resets on input", function()
		local state = Cues.new()
		Cues.step(state, 10, false)
		t.expect(Cues.nudge(state, "action:train") == nil, "no nudge before NUDGE_AFTER")
		Cues.step(state, 10.5, false)
		local nudge = assert(Cues.nudge(state, "action:train"))
		t.expect(nudge.kind == "nudge" and nudge.on == "action:train")
		Cues.step(state, 5, true)
		t.expect(Cues.nudge(state, "action:train") == nil, "input resets the idle clock")
	end)

	t.test("the nudge can be dismissed like any cue", function()
		local state = Cues.new()
		Cues.step(state, 25, false)
		local nudge = assert(Cues.nudge(state, "action:train"))
		Cues.act(state, nudge.id)
		t.expect(#Cues.visible(state, { nudge }) == 0)
	end)
end
