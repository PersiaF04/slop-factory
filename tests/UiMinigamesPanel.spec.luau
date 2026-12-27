-- UiMinigamesPanel (#1562): the Play card's grid. One bright card per listed minigame with its
-- icon, name, pitch and chip; Go names only the id; a later sync re-chips without rebuilding.
local Config = require("../games/kite-rush/Config")
local List = require("../templates/simulator/src/shared/MinigameList")
local Panel = require("../templates/simulator/src/client/ui/MinigamesPanel")
local roblox = require("@lune/roblox") :: any
local function rig()
	local taps, sent = {}, {}
	local panel = Panel.new({ rbx = roblox }, {
		list = List,
		config = Config,
		icon = function(name)
			taps[`icon:{name}`] = true
			return roblox.Instance.new("Frame")
		end,
		go = function(id)
			table.insert(sent, id)
		end,
		tap = function(button, fn)
			taps[button.Parent.Name] = fn
		end,
		font = roblox.Font.fromEnum(roblox.Enum.Font.FredokaOne),
	})
	return panel, taps, sent
end

return function(t)
	local now, live = Config.event.starts + 7300, { placeId = Config.publish.livePlaceId }
	t.test("a card per listed minigame: icon, name, pitch, chip and a big Go", function()
		local panel, taps = rig()
		panel.sync(now, live)
		for i, entry in List.list(Config, now, live) do
			local card = panel.root:FindFirstChild(entry.id)
			t.expect(card and card.Visible and card.LayoutOrder == i, entry.id)
			t.expect(card.Title.Text == entry.name and card.Pitch.Text == entry.pitch, entry.id)
			t.expect(
				card.Chip.Label.Text == entry.chip and taps[`icon:{Panel.ICONS[entry.id]}`],
				entry.id
			)
			t.expect(card.Go.Size.Y.Offset >= 44 and card.Go.Label.Text == List.TEXT.go, "big Go")
		end
	end)
	t.test("Go sends only the id; a later sync re-chips the same cards", function()
		local panel, taps, sent = rig()
		panel.sync(now)
		local rings = panel.root.rings
		taps.rings()
		t.expect(#sent == 1 and sent[1] == "rings", tostring(sent[1]))
		panel.sync(now + 25)
		t.expect(panel.root.rings == rings and rings.Chip.Label.Text == List.TEXT.open, "re-chip")
	end)
	t.test("flat bright cards: no shadows, no grey, white text in a thin ink outline", function()
		local panel = rig()
		panel.sync(now)
		for _, item in panel.root:GetDescendants() do
			local stroke = item:FindFirstChildOfClass("UIStroke")
			t.expect(not string.find(item.Name, "Shadow"), item:GetFullName())
			if item:IsA("TextLabel") then
				t.expect(
					item.TextColor3 == roblox.Color3.new(1, 1, 1) and stroke.Thickness <= 1.5,
					item.Name
				)
			elseif item:IsA("Frame") and item.Parent == panel.root then
				local c = item.BackgroundColor3
				t.expect(math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B) > 0.3, `{item.Name} hue`)
			end
		end
	end)
end
