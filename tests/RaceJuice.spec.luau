-- RaceJuice (#1756): the Sky Race's juice — the chime fires on a gate advance
-- only (never per frame or on the lobby's reset stamp), the wind streaks ride
-- the RaceSpeed multiplier and the Lite gate, and confetti lands on "result".
local fs = require("@lune/fs")
local S = require("../templates/simulator/src/shared/RaceTrack")
local J = require("../templates/simulator/src/client/RaceJuice")

return function(t)
	t.test("a pass chimes once — on the score's rise, never on a reset or repeat", function()
		t.expect(J.passed(S, 1, 2, 1, 1) == 1, "passing gate 1")
		t.expect(J.passed(S, 1, 3, 1, 2) == 2, "passing gate 2")
		t.expect(
			J.passed(S, 2, 1, 1, S.CHECKPOINTS) == S.CHECKPOINTS,
			"the wrap passes the last gate"
		)
		t.expect(J.passed(S, 1, 1, 1, 5) == nil, "the lobby's reset stamp falls silent")
		t.expect(J.passed(S, 1, 4, 1, 4) == nil, "a repeat stamp is no pass")
		t.expect(J.passed(S, 1, 2, 1, 4) == nil, "a backwards stamp is no pass")
	end)
	t.test("the boost read: RaceSpeed carries BOOST.speed, drafting alone stays under", function()
		t.expect(J.boosting(S, S.BOOST.speed), "a burst reads boosting")
		t.expect(J.boosting(S, S.BOOST.speed * (1 + S.DRAFT)), "burst plus draft too")
		t.expect(not J.boosting(S, 1 + S.DRAFT), "draft alone stays under the burst")
		t.expect(not J.boosting(S, 1), "cruising is no burst")
	end)
	t.test("the mount wires the attributes, the Lite gate and the result phase", function()
		local src = fs.readFile("templates/simulator/src/client/RaceJuice.luau")
		t.expect(src:find('GetAttributeChangedSignal("RaceNext")', 1, true), "RaceNext watch")
		t.expect(src:find('GetAttributeChangedSignal("RaceLap")', 1, true), "RaceLap watch")
		t.expect(src:find('GetAttributeChangedSignal("RaceSpeed")', 1, true), "boost on RaceSpeed")
		t.expect(src:find("env.motion.enabled()", 1, true), "the Lite / reduced-motion gate")
		t.expect(src:find('state.phase ~= "result"', 1, true), "confetti gated to the result phase")
		t.expect(src:find("env.fx.particles(", 1, true), "FxPool-capped bursts")
		t.expect(src:find("RenderStepped", 1, true) == nil, "no per-frame work")
		t.expect(src:find("sfxMuted", 1, true), "the Sound effects setting mutes the chime")
		local mount = fs.readFile("templates/simulator/src/client/RaceMount.luau")
		t.expect(mount:find("RaceJuice).mount(env, remotes, pad)", 1, true), "mounted off the pad")
	end)
end
