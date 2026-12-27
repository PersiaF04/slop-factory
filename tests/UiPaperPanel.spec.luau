-- PaperPanel (#1134): the torn-paper card chrome — offset shade sheet, 9-slice face when an
-- uploaded image id arrives, fibre gradient, ink + inset light strokes, header and a 44 pt
-- close. Under the Lune roblox fake.
local roblox = require("@lune/roblox")
local PaperPanel = require("../templates/simulator/src/client/ui/PaperPanel")
local Theme = require("../templates/simulator/src/shared/Theme")

local function env()
	return {
		rbx = roblox,
		theme = Theme,
		close = "X",
	}
end

return function(t)
	t.test("the client's env.rbx carries every global PaperPanel reads", function()
		-- The spec above passes the whole Lune roblox library, so a missing global in the
		-- real client table (Rect) crashed every menu in play while this file stayed green.
		local fs = require("@lune/fs")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local block = client:match("\nlocal env = {\n\trbx = (%b{})")
		t.expect(block ~= nil, "found the client's env.rbx table")
		local panel = fs.readFile("templates/simulator/src/client/ui/PaperPanel.luau")
		for name in panel:gmatch("rbx%.(%w+)") do
			t.expect(block:find(`\n%s*{name} = `) ~= nil, `env.rbx is missing {name}`)
		end
	end)

	t.test("shade, 9-slice face, fibre and the two strokes stack on the card", function()
		local card, body, close, face = PaperPanel.new(env(), { title = "Shop", image = 12345 })
		t.expect(card.ClassName == "Frame" and card.BackgroundTransparency == 1, "wrapper")
		local shade = card:FindFirstChild("Shade") :: any
		t.expect(
			shade ~= nil and shade.Position.Y.Offset == PaperPanel.SHADE_DROP,
			"the darker sheet sits offset below"
		)
		t.expect(face.ClassName == "ImageLabel", "the face")
		t.expect(
			face.ScaleType == roblox.Enum.ScaleType.Slice and face.Image == "rbxassetid://12345",
			"9-slice with the uploaded id"
		)
		t.expect(
			face.SliceCenter
				== roblox.Rect.new(
					PaperPanel.SLICE.left,
					PaperPanel.SLICE.top,
					PaperPanel.SLICE.right,
					PaperPanel.SLICE.bottom
				),
			"torn corners stay fixed"
		)
		t.expect(face:FindFirstChild("Fibre") ~= nil, "faint fibre gradient")
		local strokes = face:GetChildren()
		local ink, light = 0, 0
		for _, c in strokes do
			if c.ClassName == "UIStroke" then
				if c.Thickness == Theme.stroke.regular then
					ink += 1
				elseif c.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Border then
					light += 1
				end
			end
		end
		t.expect(ink == 1 and light == 1, `ink + inset light strokes ({ink},{light})`)
		t.expect(body.ClassName == "Frame" and body.Parent == face, "body inside the face")
		t.expect(close.ClassName == "TextButton" and close.Text == "X", "string-table close") -- the Shop's X (Persia, 12-27)
	end)

	t.test("no image id falls back to the flat paper face", function()
		local _, _, _, face = PaperPanel.new(env(), { title = "Shop" })
		t.expect(face.Image == "" and face.BackgroundTransparency == 0, "plain paper card")
		t.expect(
			face.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.paper),
			"the paper token"
		)
	end)

	t.test("close carries the 44 pt touch floor", function()
		local _, _, close = PaperPanel.new(env(), { title = "Shop" })
		local floor = close:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(floor ~= nil and floor.MinSize.X >= 44 and floor.MinSize.Y >= 44, "44x44 minimum")
	end)
end
