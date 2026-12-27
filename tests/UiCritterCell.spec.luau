-- CritterCell (#1141): one box-less grid cell — floating glyph or image, tilted paper tag
-- with the rarity word, equipped/favourite badges, outlined xN dupes count, and a sway
-- callback the caller feeds the shared cords loop. Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local CritterCell = require("../templates/simulator/src/client/ui/CritterCell")
local Theme = require("../templates/simulator/src/shared/Theme")

-- Lune has no GUI events: record what the cell connects so a spec can fire it.
local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn()
		end
	end
end

local function env(phone: boolean?)
	return {
		rbx = roblox,
		theme = Theme,
		phone = phone,
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}
end

local function cell(opts: any)
	return CritterCell.new(env(), opts)
end

return function(t)
	t.test("cell floats: transparent button, no tile box, square constraint", function()
		local c = cell({ name = "Puff Sprite", tag = { hex = "#3fbf5a", word = "Common" } })
		t.expect(c.ClassName == "TextButton" and c.BackgroundTransparency == 1, "no box")
		t.expect(c:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil, "square cell")
		local size = c:FindFirstChildOfClass("UISizeConstraint") :: any
		t.expect(size ~= nil and size.MinSize.X >= 44, "44pt touch floor")
	end)

	t.test("glyph shows the initial in the rarity colour with a bold ink outline", function()
		local c = cell({ name = "Gale Moth", tag = { hex = "#2457a6", word = "Rare" } })
		local glyph = c:FindFirstChild("Art"):FindFirstChild("Glyph") :: any
		t.expect(glyph.Text == "G", "name initial")
		t.expect(glyph.TextColor3 == roblox.Color3.fromHex("#2457a6"), "rarity colour")
		local stroke = glyph:FindFirstChildOfClass("UIStroke") :: any
		t.expect(
			stroke.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Contextual
				and stroke.Thickness == Theme.stroke.bold,
			"bold outline"
		)
	end)

	t.test("paper tag carries the rarity word on its colour, tilted", function()
		local c = cell({ name = "Puff Sprite", tag = { hex = "#3fbf5a", word = "Common" } })
		local tag = c:FindFirstChild("Art"):FindFirstChild("Tag") :: any
		t.expect(tag:FindFirstChild("Word").Text == "Common", "the word")
		t.expect(tag.BackgroundColor3 == roblox.Color3.fromHex("#3fbf5a"), "tag colour")
		t.expect(tag.Rotation ~= 0, "tilted like a paper tag")
	end)

	t.test("badges and count show only when set; count outlines the dupes", function()
		local plain = cell({ name = "A", tag = { hex = "#fff3d6", word = "C" } })
		t.expect(
			not plain:FindFirstChild("Equipped").Visible
				and not plain:FindFirstChild("Favourite").Visible,
			"no badges"
		)
		t.expect(not plain:FindFirstChild("Count").Visible, "count hidden at one copy")
		local rich = cell({
			name = "B",
			tag = { hex = "#fff3d6", word = "M" },
			equipped = true,
			favourite = true,
			count = 3,
		})
		t.expect(
			rich:FindFirstChild("Equipped").Visible and rich:FindFirstChild("Favourite").Visible,
			"both badges"
		)
		local count = rich:FindFirstChild("Count") :: any
		t.expect(count.Visible and count.Text == "x3", "outlined x3")
		t.expect(count:FindFirstChildOfClass("UIStroke") ~= nil, "count has an ink outline")
	end)

	t.test("image thumbnail replaces the glyph; dim fades the art and tag", function()
		local c =
			cell({ name = "X", tag = { hex = "#fff3d6", word = "C" }, image = 42, dim = true })
		local art = c:FindFirstChild("Art") :: any
		local image = art:FindFirstChild("Image") :: any
		t.expect(image ~= nil and image.Image == "rbxassetid://42", "asset image")
		t.expect(
			image.ImageTransparency > 0 and art:FindFirstChild("Tag").BackgroundTransparency > 0,
			"faded"
		)
	end)

	t.test("tap fires onTap; sway tilts the art only", function()
		local taps = 0
		local c, sway = CritterCell.new(env(), {
			name = "Tap",
			tag = { hex = "#fff3d6", word = "C" },
			onTap = function()
				taps += 1
			end,
		})
		fire(c, "Activated")
		t.expect(taps == 1, "tap connected")
		sway(1, 1)
		t.expect(math.abs(c:FindFirstChild("Art").Rotation) <= 3, "small breath tilt")
		sway(0.25, 0)
		t.expect(c:FindFirstChild("Art").Rotation == 0, "no wind, no sway")
	end)
end
