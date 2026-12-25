local StyleFx = require("../packages/framework/src/StyleFx")

return function(t)
	t.test("speed lines go all the way round, stay on screen and repeat per seed", function()
		local lines = StyleFx.speedLines(24, 7)
		t.expect(#lines == 24)
		for i, line in lines do
			local centre = (i - 1) * 15
			t.expect(
				math.abs(line.angle - centre) <= 15 * 0.3 + 1e-9,
				`line {i} strays: {line.angle}`
			)
			t.expect(
				line.length >= 0.35 and line.length <= 0.6 and line.width > 0 and line.width < 0.01
			)
		end
		local again = StyleFx.speedLines(24, 7)
		t.expect(again[5].angle == lines[5].angle and again[9].length == lines[9].length)
		t.expect(
			StyleFx.speedLines(24, 8)[5].angle ~= lines[5].angle,
			"another seed, another burst"
		)
	end)
end
