-- The viseme mapper (#982 part 3): characters become FaceControls keyframes — vowels
-- drop the jaw, bilabials close the lips, gaps rest the mouth, idle blinks are on a
-- clock, and "!" or "?" raises the brows.
local Visemes = require("../tools/skit/visemes")

-- Evenly timed chars at the fixture's ~12 chars/sec.
local function chars(text: string, step: number?): { any }
	local out, at = {}, 0.05
	for i = 1, #text do
		local c = string.sub(text, i, i)
		out[i] = { c = c, t0 = at, t1 = at + (step or 0.08) }
		at += (step or 0.08) + 0.005
	end
	return out
end

return function(t)
	t.test("vowels drop the jaw, b/m/p close the lips, u funnels", function()
		local frames = Visemes.mouth(chars("bou"))
		local byChar = {}
		for i, f in frames do
			byChar[i] = f.face
		end
		t.expect(byChar[1].LipsTogether == 1, "b closes")
		t.expect(byChar[2].JawDrop > 0.5, "o opens")
		t.expect(byChar[3].Funneler > 0.5, "u funnels")
	end)

	t.test("a gap first rests the mouth closed", function()
		local gappy = { { c = "a", t0 = 0, t1 = 0.1 }, { c = "a", t0 = 1.0, t1 = 1.1 } }
		local frames = Visemes.mouth(gappy)
		t.expect(#frames == 3, "rest frame between the gap")
		local rest = frames[2].face
		t.expect(rest.JawDrop + rest.Funneler + rest.LipsTogether + rest.MouthStretch == 0)
	end)

	t.test("blinks run on a clock and stay deterministic", function()
		local frames = Visemes.blinks(chars("a very long line of speech to blink over ok"))
		t.expect(#frames >= 2, "at least one blink")
		for i = 2, #frames do
			t.expect(frames[i].t > frames[i - 1].t, "blinks ordered")
		end
		local closed = frames[1].face
		t.expect(closed.LeftEyeClosed == 1 and closed.RightEyeClosed == 1)
	end)

	t.test("! and ? raise both brows for a beat", function()
		local frames = Visemes.brows(chars("wait. what?!"))
		t.expect(#frames == 4, "two marks, open+close each")
		t.expect(frames[1].face.LeftBrowRaiser > 0 and frames[2].face.LeftBrowRaiser == 0)
	end)

	t.test("track merges mouth, blinks and brows in time order", function()
		local track = Visemes.track(chars("In this town?!"))
		for i = 2, #track do
			t.expect(track[i].t >= track[i - 1].t, "sorted")
		end
		local hasMouth, hasBlink, hasBrow = false, false, false
		for _, f in track do
			hasMouth = hasMouth or f.face.JawDrop ~= nil
			hasBlink = hasBlink or f.face.LeftEyeClosed ~= nil
			hasBrow = hasBrow or f.face.LeftBrowRaiser ~= nil
		end
		t.expect(hasMouth and hasBlink and hasBrow)
	end)
end
