-- PaperIcon (#1184): a ShopArt-format icon becomes a square of Frames, a kraft under-disc, an
-- ink-rimmed disc of `back` and one Scale-placed scrap per shape, on Theme colours only.
-- Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local PaperIcon = require("../templates/simulator/src/client/ui/PaperIcon")
local Emblems = require("../templates/simulator/src/shared/Emblems")
local Theme = require("../templates/simulator/src/shared/Theme")

local function hex(c: any): string
	return string.format("#%02x%02x%02x", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end

return function(t)
	t.test("every emblem draws as a square paper disc with its scraps", function()
		for key, icon in Emblems do
			local root = PaperIcon.new({ rbx = roblox, theme = Theme }, icon)
			local aspect = root:FindFirstChildOfClass("UIAspectRatioConstraint") :: any
			t.expect(aspect and aspect.AspectRatio == 1, `{key}: stays square`)
			local under, disc =
				root:FindFirstChild("Under") :: any, root:FindFirstChild("Disc") :: any
			t.expect(hex(under.BackgroundColor3) == Theme.base.kraft, `{key}: kraft under-disc`)
			t.expect(under.Position.Y.Scale > disc.Position.Y.Scale, `{key}: the under-disc drops`)
			t.expect(hex(disc.BackgroundColor3) == Theme.base[icon.back], `{key}: disc colour`)
			local rim = disc:FindFirstChildOfClass("UIStroke") :: any
			t.expect(rim and rim.Thickness == Theme.stroke.regular, `{key}: an ink rim`)
			for i, s in icon.shapes do
				local scrap = disc:FindFirstChild(`Scrap{i}`) :: any
				t.expect(scrap ~= nil, `{key}: scrap {i} drawn`)
				t.expect(hex(scrap.BackgroundColor3) == Theme.base[s.colour], `{key} {i}: colour`)
				t.expect(
					math.abs(scrap.Size.X.Scale - s.w) < 1e-6 and scrap.Size.X.Offset == 0,
					`{key} {i}: Scale`
				)
				t.expect(scrap.Rotation == (s.rot or 0), `{key} {i}: rotation`)
				local corner = scrap:FindFirstChildOfClass("UICorner") :: any
				t.expect((corner.CornerRadius.Scale == 1) == (s.round == true), `{key} {i}: shape`)
				t.expect(
					(scrap:FindFirstChildOfClass("UIStroke") ~= nil) == (s.edge == true),
					`{key} {i}: edge`
				)
			end
		end
	end)

	t.test("an event theme recolours the icon without code changes", function()
		local tokens = Theme.event(Theme.base, "#ff6fae")
		local root = PaperIcon.new({ rbx = roblox, theme = Theme, tokens = tokens }, Emblems.crate)
		local first = (root:FindFirstChild("Disc") :: any):FindFirstChild("Scrap1") :: any
		t.expect(hex(first.BackgroundColor3) == tokens.kraft, "kraft follows the event theme")
	end)
end
