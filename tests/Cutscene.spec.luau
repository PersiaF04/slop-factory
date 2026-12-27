-- Cutscene beats (#1216): every beat fits in 6 s, its path eases through the keys, the keep
-- lands, and reduced motion holds one still frame with the caption up.
local Cutscene = require("../templates/simulator/src/shared/Cutscene")

return function(t)
	t.test("every beat is captioned, keyed in order and never over 6 s", function()
		for id, beat in Cutscene.BEATS do
			t.expect(beat.id == id and Cutscene.TEXT[id] ~= nil, id)
			t.expect(Cutscene.length(beat) <= Cutscene.MAX, `{id}: {beat.length}`)
			t.expect(beat.keys[1].at == 0 and beat.keys[#beat.keys].at <= beat.length, id)
			for i = 2, #beat.keys do
				t.expect(beat.keys[i].at > beat.keys[i - 1].at, `{id} key {i}`)
			end
		end
		t.expect(Cutscene.beat("keep") == Cutscene.BEATS.keep and not Cutscene.beat(5))
	end)
	t.test("the path hits each key and eases between them", function()
		local beat = Cutscene.BEATS.breach
		local eye = Cutscene.sample(beat, 0)
		local first = beat.keys[1].eye
		t.expect(
			eye.x == first.x and eye.y == first.y and eye.z == first.z,
			"starts on the first key"
		)
		local mid = Cutscene.sample(beat, (beat.keys[1].at + beat.keys[2].at) / 2)
		t.expect(math.abs(mid.y - (beat.keys[1].eye.y + beat.keys[2].eye.y) / 2) < 1e-6)
		local early = Cutscene.sample(beat, 0.1) -- sine in-out: slow off the key
		t.expect(early.y - beat.keys[1].eye.y < (beat.keys[2].eye.y - beat.keys[1].eye.y) * 0.1)
		t.expect(Cutscene.sample(beat, 99) == beat.keys[#beat.keys].eye, "holds the end")
	end)
	t.test("the keep drops into place; the bars ease in and out", function()
		local keep = Cutscene.BEATS.keep
		t.expect(Cutscene.drop(keep, 0) == keep.drop.height and Cutscene.drop(keep, 4) == 0)
		t.expect(Cutscene.drop(keep, 1) > Cutscene.drop(keep, 2), "sinks")
		t.expect(Cutscene.drop(Cutscene.BEATS.rebirth, 0) == 0, "no drop")
		t.expect(Cutscene.bars(keep, 0) == 0 and Cutscene.bars(keep, 2) == 1)
		t.expect(Cutscene.bars(keep, 0.1) < 1 and Cutscene.bars(keep, 5.4) < 1)
		t.expect(Cutscene.bars(keep, 5.5) == 0, "gone at the end")
	end)
	t.test("captions read mid-beat, and every cue lands inside its beat", function()
		local keep = Cutscene.BEATS.keep
		t.expect(Cutscene.caption(keep, 0.2) == nil and Cutscene.caption(keep, 5.3) == nil)
		t.expect(Cutscene.caption(keep, 2) == Cutscene.TEXT.keep)
		for id, beat in Cutscene.BEATS do
			for _, cue in beat.cues or {} do
				t.expect(cue.at > 0 and cue.at < beat.length, id)
			end
		end
	end)
	t.test("reduced motion: one still frame, no drop, bars and caption up at once", function()
		local keep = Cutscene.BEATS.keep
		t.expect(Cutscene.length(keep, true) == Cutscene.REDUCED)
		t.expect(Cutscene.sample(keep, 0, true) == keep.keys[#keep.keys].eye)
		t.expect(Cutscene.drop(keep, 0, true) == 0 and Cutscene.bars(keep, 0, true) == 1)
		t.expect(Cutscene.caption(keep, 0, true) == Cutscene.TEXT.keep)
	end)
	t.test("the client mounts Cutscenes in the hub and the dune place", function()
		local fs = require("@lune/fs")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local _, mounts = string.gsub(init, "task.spawn%(require%(script.Cutscenes%).mount, {", "")
		t.expect(mounts == 2, `{mounts} mounts`)
		local player = fs.readFile("templates/simulator/src/client/Cutscenes.luau")
		t.expect(string.find(player, "UnbindFromRenderStep(Cutscenes.NAME)", 1, true), "unbinds")
		t.expect(string.find(player, "done:FireServer(skipped)", 1, true), "reports early ends")
	end)
end
