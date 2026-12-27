-- RarityCue (#1196): colour-blind cues under the Lune roblox fake. Nothing is built while the
-- setting is off; turning it on stripes and badges every stamped chip once, under its text; a
-- repaint with another rarity rebuilds; turning it off hides them.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local RarityCue = require("../templates/simulator/src/client/ui/RarityCue")
local RarityCues = require("../templates/simulator/src/shared/RarityCues")
local Theme = require("../templates/simulator/src/shared/Theme")

local function count(chip: any, name: string): number
	local n = 0
	for _, kid in chip:GetChildren() do
		n += if kid.Name == name then 1 else 0
	end
	return n
end

return function(t)
	t.test("cues build lazily, sit under the text, rebuild on a new rarity and hide", function()
		local rarities = Config.collection.rarities -- motion: IconArt only reads it on a bump
		local cues = RarityCue.new({
			rbx = roblox,
			motion = {},
			theme = Theme,
			rules = RarityCues,
			rarities = rarities,
		})
		local root = roblox.Instance.new("Frame")
		local tag = roblox.Instance.new("Frame")
		tag.Parent = root
		local disc = roblox.Instance.new("Frame")
		disc.Parent = root
		cues.stamp(tag, "Rare", { icon = true })
		cues.stamp(disc, "Common", { pattern = true })
		t.expect(#tag:GetChildren() == 0, "nothing built while the setting is off")

		cues.set(true)
		t.expect(count(tag, "CuePattern") == 1 and count(tag, "CueIcon") == 1, "Rare: one diagonal")
		local stripes = tag:FindFirstChild("CuePattern") :: any
		t.expect(stripes.ZIndex == 0, "stripes lie under the chip's text")
		t.expect(stripes:FindFirstChildOfClass("UIGradient").Rotation == 45)
		t.expect(#disc:GetChildren() == 0, "the commonest tier is plain")

		cues.stamp(tag, "Rare", { icon = true })
		t.expect(#tag:GetChildren() == 2, "the same rarity builds nothing twice")
		cues.stamp(tag, "Legendary", { icon = true })
		t.expect(count(tag, "CuePattern") == 2 and count(tag, "CueIcon") == 1, "rebuilt: plaid")

		cues.set(false)
		for _, kid in tag:GetChildren() do
			t.expect(kid.Visible == false, `{kid.Name} hidden`)
		end
		cues.set(true)
		t.expect((tag:FindFirstChild("CueIcon") :: any).Visible, "shown again, not rebuilt")
		t.expect(#tag:GetChildren() == 3)
	end)
end
