-- The Sky Obby's first-climb hint (#1756 playtest): up a few seconds or to the first
-- checkpoint of the first run, then one fade, never again.
local ObbyHint = require("../templates/simulator/src/client/ObbyHint")
local fs = require("@lune/fs")

local function step(index: number): any
	return { id = "s" .. index, index = index, of = 3 }
end

return function(t)
	t.test("it hides at the first checkpoint, with one fade", function()
		local clock = 0
		local gate = ObbyHint.new(function()
			return clock
		end)
		t.expect(gate(nil) == "hide", "nothing guided yet: nothing to fade")
		t.expect(gate(step(1)) == "show", "the first step shows")
		clock = 2
		t.expect(gate(step(2)) == "show", "the checkpoint line shows")
		t.expect(gate(step(3)) == "fade", "Step2 taken: the chest's line never shows")
		t.expect(gate(step(3)) == "hide" and gate(nil) == "hide", "faded once")
	end)

	t.test("it hides after SHOW seconds even mid-step", function()
		local clock = 100
		local gate = ObbyHint.new(function()
			return clock
		end)
		t.expect(gate(step(1)) == "show")
		clock += ObbyHint.SHOW - 0.1
		t.expect(gate(step(1)) == "show", "still in its few seconds")
		clock += 0.2
		t.expect(gate(step(1)) == "fade", "out of time")
		t.expect(ObbyHint.SHOW <= 8, "a few seconds, not the climb")
	end)

	t.test("a later run never shows it again", function()
		local clock = 0
		local gate = ObbyHint.new(function()
			return clock
		end)
		gate(step(1))
		t.expect(gate(nil) == "fade", "the first run fell before Step2: fade it")
		clock = 60
		t.expect(gate(step(1)) == "hide", "the next guided run stays clean")
	end)

	t.test("the client tutor gates the overlay through ObbyHint and fades it", function()
		local src = fs.readFile("templates/simulator/src/client/ObbyTutor.luau")
		t.expect(src:find("ObbyHint.new(", 1, true) ~= nil, "the gate is mounted")
		t.expect(src:find("show(if payload", 1, true) ~= nil, "every sync passes the gate")
		t.expect(src:find("overlay.render(if payload", 1, true) == nil, "no ungated render")
	end)
end
