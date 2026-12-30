-- UiCritterBook (#1756): the Critter Index mounts on engine fakes — entries paint rarity-sorted,
-- undiscovered ones head for silhouettes, the header counts found/total, the card fits the
-- phone's safe area.
local roblox = require("@lune/roblox") :: any
local CritterBook = require("../templates/simulator/src/client/ui/CritterBook")
local CritterIndex = require("../templates/simulator/src/shared/CritterIndex")
local CritterSlot = require("../templates/simulator/src/client/ui/CritterSlot")
local TextInk = require("../templates/simulator/src/shared/TextInk")
local Theme = require("../templates/simulator/src/shared/Theme")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")

local function nop() end

-- One zone, `n` critters alternating Common/Rare; the Gifts page stays empty.
local function config(n: number)
	local pets = {}
	for i = 1, n do
		pets[i] =
			{ id = `pet{i}`, name = `Pet {i}`, rarity = if i % 4 == 0 then "Rare" else "Common" }
	end
	return {
		zones = { { id = "meadow", name = "Meadow", egg = { name = "Meadow Egg" } } },
		egg = { name = "Meadow Egg" },
		collection = {
			rarities = { { name = "Common", weight = 1 }, { name = "Rare", weight = 1 } },
			collectibles = pets,
		},
		train = { currency = "Breeze" },
	}
end

-- A recording CritterSlot: the spec counts what the grid builds and what each paints.
local function fakeSlot(made: { any })
	return {
		new = function(_env: any, parent: any, _order: number, _phone: boolean, _tap: any)
			local s = { button = roblox.Instance.new("TextButton"), entry = nil }
			s.button.Parent = parent
			table.insert(made, s)
			function s.paint(entry: any)
				s.entry, s.button.Visible = entry, true
			end
			function s.hide()
				s.entry, s.button.Visible = nil, false
			end
			return s
		end,
	}
end

local function rig(n: number, held: any?)
	local made = {}
	local book = CritterBook.mount({
		rbx = roblox,
		motion = { press = nop, open = nop, tween = nop, scale = nop, enabled = nop },
	}, {
		card = roblox.Instance.new("Frame"),
		body = roblox.Instance.new("ScrollingFrame"),
		config = config(n),
		phone = true,
		colour = function(rarity: string)
			return if rarity == "Rare" then "#5aa5ff" else "#cccccc"
		end,
		index = CritterIndex,
		tokens = Theme,
		ink = TextInk,
		slot = fakeSlot(made),
		tap = nop, -- Lune instances have no Activated to connect
	})
	if held then
		book.refresh(held)
	end
	return book, made
end

-- The count chip's text: the TextLabel in the body's first strip.
local function headerText(made: { any }): string
	local head = made[1].button.Parent.Parent -- the grid's sibling strips live on the body
	for _, node in head:GetChildren() do
		if node.ClassName == "Frame" and node.LayoutOrder == 1 then
			return node:FindFirstChildOfClass("TextLabel").Text
		end
	end
	return ""
end

return function(t)
	t.test("entries paint in page order: rarity-sorted, undiscovered ones locked", function()
		local _, made = rig(9)
		local entries = CritterIndex.pages(config(9), {})[1].entries
		local prev = 0
		for i, s in made do
			t.expect(s.entry.id == entries[i].id, `slot {i} paints {entries[i].id}`)
			t.expect(s.entry.rank >= prev, "rarity rank never drops")
			prev = s.entry.rank
			t.expect(not s.entry.found, "a fresh save's entries paint locked")
		end
		local look = CritterSlot.look(Theme, made[1].entry, "#cccccc", "???")
		t.expect(look.mark == "?" and look.name == "???", "the locked silhouette look")
	end)

	t.test("the header counts found over total across the book", function()
		local _, made = rig(9)
		t.expect(headerText(made) == "0/9 found", headerText(made))
		local _, kept = rig(9, { a = { id = "pet1" }, b = { id = "pet4" }, dupe = { id = "pet4" } })
		t.expect(headerText(kept) == "2/9 found", headerText(kept)) -- dupes count once
		t.expect(kept[1].entry.found, "a found entry repaints lit")
	end)

	t.test("the card stays inside the phone's safe area", function()
		local s = Fit.SCREENS.phone
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.panel, area)
		t.expect(r.x >= area.x and r.x + r.width <= area.x + area.width, "the card's width")
		t.expect(r.y >= area.y and r.y + r.height <= area.y + area.height, "the card's height")
	end)
end
