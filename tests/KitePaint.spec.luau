-- KitePaint (#1170): one transparency over a kite or its line's critters, and back exactly.
local KitePaint = require("../templates/simulator/src/client/KitePaint")
local F = require("./KiteFakes")

local function kite()
	local m = F.node("Model")
	local sail = F.add(m, F.node("Part", { Transparency = 0.35 }))
	local beam = F.add(sail, F.node("Beam", { Transparency = F.ramp(0, 0) }))
	local trail = F.add(sail, F.node("Trail", { Transparency = F.ramp(0.25, 1) }))
	local rope = F.add(m, F.node("RopeConstraint", { Visible = true }))
	local tag = F.add(m, F.node("BillboardGui", { Enabled = false }))
	return m, { sail = sail, beam = beam, trail = trail, rope = rope, tag = tag }
end

local function values(seq)
	return seq.Keypoints[1].Value, seq.Keypoints[2].Value
end

return function(t)
	t.test("a fade sits on the parts' own transparency and scales strings and streamers", function()
		local paint = KitePaint.new(F.Seq, F.Key)
		local m, k = kite()
		paint(m, 0.75)
		t.expect(k.sail.Transparency == 0.35 + 0.65 * 0.75, "scaled from its own 0.35")
		local b0, b1 = values(k.beam.Transparency)
		t.expect(b0 == 0.75 and b1 == 0.75, "the string fades")
		local t0, t1 = values(k.trail.Transparency)
		t.expect(t0 == 0.25 + 0.75 * 0.75 and t1 == 1, "the streamer keeps its own ramp")
		t.expect(k.rope.Visible == true and k.tag.Enabled == false, "a faded rope still shows")
	end)

	t.test("hidden drops the rope; clear restores every own value exactly", function()
		local paint = KitePaint.new(F.Seq, F.Key)
		local m, k = kite()
		local trail = k.trail.Transparency
		paint(m, 1)
		t.expect(k.sail.Transparency == 1 and k.rope.Visible == false)
		t.expect(values(k.beam.Transparency) == 1)
		paint(m, 0.5)
		t.expect(values(k.trail.Transparency) == 0.25 + 0.75 * 0.5, "scaled from its own, not 1")
		paint(m, 0)
		t.expect(k.sail.Transparency == 0.35 and k.trail.Transparency == trail)
		t.expect(k.rope.Visible == true and k.tag.Enabled == false, "a hidden tag stays hidden")
	end)

	t.test("a hidden critter stays hidden when the camera resets its modifier", function()
		local paint = KitePaint.new(F.Seq, F.Key)
		local ball = F.node("Part", { Transparency = 0 }) -- a critter with no art: the root itself
		paint(ball, 1)
		ball.LocalTransparencyModifier = 0 -- what Roblox's camera does to character parts each frame
		t.expect(ball.Transparency == 1, "Hide holds: the paint is on Transparency")
	end)
end
