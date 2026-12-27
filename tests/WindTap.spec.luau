-- WindTap (#1137): rapid gains aggregate into one rising number, the tap point stays on the
-- button, and the kite string's tug grows with the streak and rests exactly at f = 0.
local WindTap = require("../templates/simulator/src/shared/WindTap")
local Feedback = require("../packages/framework/src/Feedback")
local fs = require("@lune/fs")

return function(t)
	t.test("gains inside the window build one number; a pause starts a fresh one", function()
		local run = WindTap.new()
		t.expect(WindTap.add(run, 3, 10) == true, "the first gain starts a run")
		t.expect(
			WindTap.add(run, 3, 10.2) == false and WindTap.add(run, 4, 10.7) == false,
			"merged"
		)
		t.expect(run.total == 10 and run.count == 3, `total {run.total}`)
		t.expect(WindTap.text(run, "Breeze", Feedback.short) == "+10 Breeze", "the shown text")
		t.expect(not WindTap.live(run, 10.7 + WindTap.WINDOW + 0.01), "the window closes")
		t.expect(WindTap.add(run, 5, 12) == true and run.total == 5 and run.count == 1, "fresh")
	end)

	t.test("the number rises and grows with the streak, capped", function()
		local run = WindTap.new()
		WindTap.add(run, 1, 0)
		t.expect(WindTap.rise(run) == 0 and WindTap.grow(run) == 1, "a single gain sits still")
		for i = 1, 40 do
			WindTap.add(run, 1, i * 0.1)
		end
		t.expect(WindTap.rise(run) == WindTap.RISE_MAX, "rise capped")
		t.expect(WindTap.grow(run) == WindTap.GROW_MAX, "growth capped")
	end)

	t.test("the tap point is clamped onto the button; no tap means its centre", function()
		local rect = { x = 600, y = 250, w = 120, h = 60 }
		local x, y = WindTap.place(nil, nil, rect)
		t.expect(x == 660 and y == 280, "centre")
		x, y = WindTap.place(630, 260, rect)
		t.expect(x == 630 and y == 260, "a tap inside stays put")
		x, y = WindTap.place(900, 10, rect)
		t.expect(x == 720 and y == 250, "a stray point lands on the edge")
	end)

	t.test("the tug grows with the streak, capped, and f = 0 is the rest curve", function()
		t.expect(WindTap.tug(1) == WindTap.TUG.base, "first tap")
		t.expect(WindTap.tug(3) > WindTap.tug(2), "a streak pulls harder")
		t.expect(
			WindTap.tug(100) == WindTap.TUG.max and WindTap.TUG.max < 1,
			"never fully straight"
		)
		local c0, c1 = WindTap.curve(-3, 0, 0)
		t.expect(c0 == -3 and c1 == 0, "rest")
		c0, c1 = WindTap.curve(-3, 0, 0.5)
		t.expect(c0 == -1.5 and c1 > 0, "taut near end, counter-kick at the kite")
	end)

	t.test("the swoosh burst fits the FxPool budget", function()
		t.expect(WindTap.SWOOSH.count >= 1 and WindTap.SWOOSH.count <= 8, "<= 8 particles")
	end)

	t.test("Train wires the tap and the server-confirmed gain into TapWind", function()
		local src = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(src, "require(script.ui.TapWind).mount(env", 1, true) ~= nil,
			"mounted"
		)
		t.expect(string.find(src, "env.tapWind.tap()", 1, true) ~= nil, "the tap")
		local gain = string.find(src, "env.tapWind.gain(now - last)", 1, true)
		t.expect(gain ~= nil, "the gain, from the leaderstats change")
	end)
end
