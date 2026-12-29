-- RingShape (#1756): the part-torus layout maths — SEG cylinder segments seated on the
-- ring's circle, each rolled so its axis lies on the tangent, spanning more than a chord
-- so neighbours overlap (no seams), at a real hoop's tube ratio — and the body's mesh
-- hook (one MeshPart instead of SEG parts once a torus mesh exists).
local FakeUi = require("./FakeUi")
local RingShape = require("../templates/simulator/src/client/ui/RingShape")
local RingBodies = require("../templates/simulator/src/client/RingBodies")

return function(t)
	t.test("seats stand on the circle, rolled onto the tangent", function()
		local r, seg = 30, RingShape.SEG
		for j = 1, seg do
			local x, y, roll = RingShape.seat(r, seg, j)
			t.expect(math.abs((x * x + y * y) ^ 0.5 - r) < 1e-6, "on the circle")
			local a = (j - 1) * (2 * math.pi / seg)
			t.expect(
				math.abs(math.cos(roll) + math.sin(a)) < 1e-6
					and math.abs(math.sin(roll) - math.cos(a)) < 1e-6,
				"rolled to the tangent (-sin a, cos a)"
			)
		end
	end)

	t.test("span overlaps the chord and the tube is a hoop's ratio", function()
		local r, seg = 30, RingShape.SEG
		t.expect(RingShape.span(r, seg) > RingShape.chord(r, seg), "segments overlap")
		t.expect(RingShape.span(r, seg) < 2 * RingShape.chord(r, seg), "but stay short")
		t.expect(
			RingShape.tube(r) == r * RingShape.TUBE and RingShape.TUBE < 0.2,
			"a real hoop's thin tube, not the old fat boxes"
		)
		t.expect(RingShape.seg(true) == RingShape.SEG_LITE, "Lite drops to the small ring")
	end)

	t.test("build draws cylinders, lay seats them, tint lights the next Neon", function()
		local rbx = FakeUi.world()
		local body = RingBodies.build(rbx)
		t.expect(#body.parts == RingShape.SEG, "SEG cylinder segments")
		RingBodies.lay(body, rbx, 30)
		for j, slot in body.parts do
			t.expect(slot.part.Shape == rbx.Enum.PartType.Cylinder, "a cylinder")
			local x, y = RingShape.seat(30, RingShape.SEG, j)
			local p = slot.offset.Position
			t.expect(
				math.abs(p.X - x) < 1e-6 and math.abs(p.Y - y) < 1e-6,
				"the part sits on its seat"
			)
			t.expect(math.abs(slot.part.Size.Y - RingShape.tube(30)) < 1e-6, "the tube's diameter")
		end
		t.expect(
			#RingBodies.build(rbx, { seg = RingBodies.SEG_LITE }).parts == RingShape.SEG_LITE,
			"the Lite ring draws fewer segments"
		)
		RingBodies.tint(body, rbx, RingBodies.COLORS.next, true)
		t.expect(
			body.parts[1].part.Material == rbx.Enum.Material.Neon,
			"the next ring's Neon rim"
		)
		RingBodies.tint(body, rbx, RingBodies.COLORS.far)
		t.expect(
			body.parts[1].part.Material == rbx.Enum.Material.SmoothPlastic,
			"faint rings stay SmoothPlastic"
		)
	end)

	t.test("the mesh hook swaps a ring to one part", function()
		local rbx = FakeUi.world()
		local proto = {}
		function proto:Clone()
			return { Anchored = false, CanCollide = true, Parent = nil, Size = nil }
		end
		local body = RingBodies.build(rbx, { mesh = proto })
		t.expect(#body.parts == 1, "one MeshPart, not SEG cylinders")
		RingBodies.lay(body, rbx, 30)
		local d, _, tube = RingShape.meshSize(30)
		t.expect(
			body.parts[1].part.Size.X == d and body.parts[1].part.Size.Z == tube,
			"the mesh scales to the ring"
		)
	end)
end
