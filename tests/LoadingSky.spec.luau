-- LoadingSky (#1427): the loading screen's parallax torn-paper cloud bands.
local roblox = require("@lune/roblox")
local LoadingSky = require("../templates/simulator/src/first/LoadingSky")
local Loading = require("../templates/simulator/src/first/Loading")

return function(t)
	t.test("drift slides left one screen and wraps, never past the band's second half", function()
		t.expect(LoadingSky.drift(0.01, 0) == 0, "starts in place")
		t.expect(math.abs(LoadingSky.drift(0.01, 50) + 0.5) < 1e-9, "half a screen at 50 s")
		t.expect(math.abs(LoadingSky.drift(0.01, 150) + 0.5) < 1e-9, "wraps after one screen")
		for s = 0, 400, 7 do
			local x = LoadingSky.drift(0.016, s)
			t.expect(x <= 0 and x > -1, `in range at {s} s ({x})`)
		end
		t.expect(LoadingSky.drift(0.01, -5) == 0, "no negative time")
	end)

	t.test("near bands drift faster and the far bands are paler", function()
		local L = LoadingSky.LAYERS
		for i = 2, #L do
			t.expect(L[i].speed > L[i - 1].speed, `band {i} is faster`)
			t.expect(L[i].alpha <= L[i - 1].alpha, `band {i} is no paler`)
		end
	end)

	t.test("each band is two screens of the same puffs, so the wrap is seamless", function()
		local sky = roblox.Instance.new("Frame")
		local bands = LoadingSky.build(roblox, sky, roblox.Color3.new(1, 1, 1), roblox.Color3.new())
		t.expect(#bands == #LoadingSky.LAYERS and bands[1].Parent == sky, "every band built")
		local band = bands[1]
		t.expect(band.Size.X.Scale == 2, "two screens wide")
		for j = 1, #LoadingSky.PUFFS do
			local a, b = band[`Puff0{j}`], band[`Puff1{j}`]
			t.expect(
				math.abs(b.Position.X.Scale - a.Position.X.Scale - 0.5) < 1e-5,
				`puff {j} repeats`
			)
			-- Solid now, mixed toward the sky by the band's fade, so overlaps show no seams (Persia, 12-27)
			local edge = roblox.Color3.new():Lerp(sky.BackgroundColor3, LoadingSky.LAYERS[1].alpha)
			t.expect(band[`Edge0{j}`].BackgroundColor3 == edge, "a torn shade edge")
		end
	end)

	t.test("an uploaded cloud id swaps each puff for the paper art, which needs no edge", function()
		local sky, white = roblox.Instance.new("Frame"), roblox.Color3.new(1, 1, 1)
		local band = LoadingSky.build(roblox, sky, white, roblox.Color3.new(), 123)[1]
		local puff = band.Puff01
		t.expect(
			puff.ClassName == "ImageLabel" and puff.Image == "rbxassetid://123",
			puff.ClassName
		)
		t.expect(
			math.abs(puff.ImageTransparency - LoadingSky.LAYERS[1].alpha) < 1e-6,
			"far bands stay paler"
		)
		t.expect(
			band:FindFirstChild("Edge01") == nil and #band:GetChildren() == 2 * #LoadingSky.PUFFS
		)
		local frames = LoadingSky.build(roblox, sky, white, roblox.Color3.new(), 0)[1]
		t.expect(
			frames.Puff01.ClassName == "Frame" and frames:FindFirstChild("Edge01"),
			"0 keeps the Frames"
		)
	end)

	t.test("the loading screen's sky carries the bands", function()
		local s = Loading.build(roblox, "Kite Rush", Loading.TIPS[1])
		t.expect(#s.clouds == #LoadingSky.LAYERS and s.clouds[1].Parent.Name == "Sky")
		local art = Loading.build(roblox, "Kite Rush", Loading.TIPS[1], 123)
		t.expect(art.clouds[1].Puff01.Image == "rbxassetid://123", "the screen passes the id on")
	end)
end
