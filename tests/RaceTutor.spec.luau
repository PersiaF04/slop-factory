-- RaceTutor (#1756 R-TUTOR): ghost path, signal-gated steps, first-run gate, wiring.
local fs = require("@lune/fs")
local S = require("../templates/simulator/src/shared/RaceTrack")
local track = require("../templates/simulator/src/shared/RaceTracks")[1]
local RT = require("../templates/simulator/src/client/RaceTutor")
local function d3(a: any, b: any)
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
end
return function(t)
	t.test("ghostAt hits every ring offset and wraps cleanly", function()
		for k = 1, S.CHECKPOINTS do
			t.expect(d3(RT.ghostAt(S, track, (k - 1) / S.CHECKPOINTS), S.ring(track, k)) < 1e-4)
		end
		local g0, g1 = RT.ghostAt(S, track, 0), RT.ghostAt(S, track, 1)
		local p, q = RT.ghostAt(S, track, 0.25), RT.ghostAt(S, track, 0.26)
		t.expect(d3(g0, g1) < 1e-4 and d3(p, q) > 1)
	end)
	t.test("shouldRun gates first-time racers; steps advance on signals and skip", function()
		local ok = RT.shouldRun({ active = "race", done = {} })
		local done = RT.shouldRun({ active = "race", done = { race = true } })
		t.expect(ok and not done and not RT.shouldRun({ active = "dive" }))
		local st, sk = RT.new(), RT.new()
		t.expect(RT.current(st).id == "steer" and not RT.advance(st, "ring"))
		t.expect(RT.advance(st, "steer") and RT.current(st).id == "ring" and RT.advance(st, "ring"))
		t.expect(RT.current(st).id == "boost" and RT.advance(st, "boost") and not RT.current(st))
		t.expect(RT.advance(sk, "skip") and RT.current(sk) == nil)
		-- #1902 R13: the tutorial caps at TUTOR_SECS in total — it suppresses
		-- off-course flags while it shows, so it can't sit forever.
		local tm = RT.new()
		t.expect(
			RT.timeout(tm) and not RT.current(tm) and tm.done == true,
			"the cap ends the whole tutorial, not one step"
		)
		t.expect(not RT.timeout(tm), "a finished tutorial times out nothing")
	end)
	t.test("client mounts on Game (never HUD), reuses TutorOverlay, wires signals", function()
		local mount = fs.readFile("templates/simulator/src/client/RaceMount.luau")
		local view = fs.readFile("templates/simulator/src/client/RaceTutor.luau")
		local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
		local rv = fs.readFile("templates/simulator/src/client/RaceView.luau")
		local m = mount:find("RaceTutor).mount(env, remotes, pad)", 1, true)
		local g = view:find("TutorOverlay", 1, true)
			and view:find('env.layers.get("Game")', 1, true)
		t.expect(m and g and not view:find('"HUD"', 1, true))
		t.expect(view:find("TutorialSync", 1, true))
		t.expect(
			view:find("slim = true", 1, true)
				and not view:find("aim = function", 1, true)
				and not view:find("project = function", 1, true),
			"the slim pill mounts with no screen reticle deps"
		)
		t.expect(fly:find("onRaceTutor", 1, true) and rv:find("onRaceTutor", 1, true))
		t.expect(
			view:find("TUTOR_SECS", 1, true) and view:find("RaceTutor.timeout(", 1, true),
			"the tutorial times out instead of sitting forever"
		)
	end)
end
