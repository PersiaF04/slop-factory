-- The Studio runner's pure helpers (#982 part 4): face frames step-hold at a time,
-- camera sizes map to back/up offsets, and pose data covers the shot gestures.
local Runner = require("../tools/skit/runner")

return function(t)
	t.test("faceAt step-holds the latest frame's controls", function()
		local track = {
			{ t = 0, face = { JawDrop = 0.8, MouthStretch = 0.2 } },
			{ t = 0.5, face = { JawDrop = 0, LipsTogether = 1 } },
		}
		local mid = Runner.faceAt(track, 0.2)
		t.expect(mid.JawDrop == 0.8 and mid.MouthStretch == 0.2)
		local late = Runner.faceAt(track, 0.9)
		t.expect(late.JawDrop == 0 and late.LipsTogether == 1)
		t.expect(late.MouthStretch == 0.2, "earlier controls hold")
	end)

	t.test("every camera size frames and unknown falls back to medium", function()
		for _, size in { "close", "medium", "wide", "aerial" } do
			local back, up = Runner.framing(size)
			t.expect(back > 0 and up >= 0, size)
		end
		local back = Runner.framing("nonsense")
		t.expect(back == Runner.CAMERA.medium.back)
	end)

	t.test("poses cover every shot-list gesture", function()
		for _, g in { "idle", "point", "walk", "glide", "panic", "swirl", "laugh" } do
			t.expect(Runner.POSES[g] ~= nil, `no pose for {g}`)
		end
	end)
end
