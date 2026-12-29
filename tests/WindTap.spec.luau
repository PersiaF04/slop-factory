-- WindTap (#1137): rapid gains aggregate into one rising number, the tap point stays on the
-- button, and the kite string's tug grows with the streak, capped.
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

	-- Rise and growth are capped at nothing now: the number sits still (Persia, 12-26).
	t.test("the number's rise and growth stay within their caps", function()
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

	t.test("the tug grows with the streak, capped", function()
		t.expect(WindTap.tug(1) == WindTap.TUG.base, "first tap")
		t.expect(WindTap.tug(3) > WindTap.tug(2), "a streak pulls harder")
		t.expect(
			WindTap.tug(100) == WindTap.TUG.max and WindTap.TUG.max < 1,
			"capped below a full tug"
		)
	end)

	t.test("streak juice: the whoosh pitches up and the wobble grows, both capped", function()
		t.expect(WindTap.pitch(1) == 1 and WindTap.shake(1) == 0, "a lone tap is flat and still")
		t.expect(WindTap.pitch(3) > WindTap.pitch(2), "a streak climbs")
		t.expect(WindTap.shake(3) > WindTap.shake(2), "a streak wobbles more")
		t.expect(
			WindTap.pitch(100) == WindTap.JUICE.pitchMax
				and WindTap.shake(100) == WindTap.JUICE.shakeMax,
			"both capped"
		)
		t.expect(WindTap.JUICE.shakeMax <= 1, "a subtle wobble, never a seasick one")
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
		t.expect(
			string.find(src, "camera = env.camera", 1, true) ~= nil
				and string.find(src, "sfx = sfx", 1, true) ~= nil,
			"the streak juice's camera and whoosh are wired"
		)
	end)

	-- Persia, 12-29: "get rid of the train soundeffect ... only just show the number".
	t.test("Train taps are silent and show only the rising +N", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local at = init:find("env.tapWind = require(script.ui.TapWind).mount(env, {", 1, true)
		t.expect(at ~= nil, "Train mounts TapWind")
		local opts = init:sub(at, (init:find("})", at, true)))
		t.expect(opts:find("sfx", 1, true) == nil, "no sound cue")
		t.expect(opts:find("camera", 1, true) == nil, "no camera wobble")
		t.expect(opts:find("numberOnly = true", 1, true) ~= nil, "no swoosh or kite tug")
	end)
end
