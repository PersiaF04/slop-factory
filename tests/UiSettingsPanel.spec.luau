-- SettingsPanel (#1567): the Settings card's control stack — two volume sliders, two
-- kite toggles, a Reset camera action — assembled under one SelectionGroup root.
-- apply() fans a synced settings table out to every row. Runs under the Lune fake.
local roblox = require("@lune/roblox")
local SettingsPanel = require("../templates/simulator/src/client/ui/SettingsPanel")
local Theme = require("../templates/simulator/src/shared/Theme")

local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string, input: any)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn(input)
		end
	end
end

local function env()
	return {
		rbx = roblox,
		theme = Theme,
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}
end

local function mount(sent: { any }, resets: { number })
	return SettingsPanel.mount(env(), {
		parent = roblox.Instance.new("Frame"),
		send = function(key: string, value: any)
			table.insert(sent, { key = key, value = value })
		end,
		resetCamera = function()
			table.insert(resets, 1)
		end,
	})
end

local function find(parent: any, name: string): any
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end

return function(t)
	t.test("the root stacks rows in a SelectionGroup the pad can walk", function()
		local p = mount({}, {})
		t.expect(
			p.root.SelectionGroup and p.root:FindFirstChildOfClass("UIListLayout") ~= nil,
			"list-stacked selection group"
		)
		for _, name in { "Rowmusic", "Rowsfx", "RowhideKites", "RowhideOwnKite", "RowresetCamera" } do
			t.expect(find(p.root, name) ~= nil, `missing {name}`)
		end
	end)

	t.test("apply() echoes every synced setting into the rows without sending", function()
		local sent = {}
		local p = mount(sent, {})
		p.apply({ music = 40, sfx = 100, hideKites = true, hideOwnKite = false })
		local musicKnob =
			find(p.root, "Rowmusic"):FindFirstChild("Rail"):FindFirstChild("Knob") :: any
		t.expect(math.abs(musicKnob.Position.X.Scale - 0.4) < 0.001, "music at 40%")
		t.expect(find(p.root, "RowhideKites"):FindFirstChild("Pill").Text == "On", "kites pill on")
		t.expect(find(p.root, "RowhideOwnKite"):FindFirstChild("Pill").Text == "Off", "own off")
		t.expect(#sent == 0, "apply never sends")
	end)

	t.test("each row sends its own key through the shared intent", function()
		local sent = {}
		local p = mount(sent, {})
		fire(find(p.root, "RowhideKites"), "Activated")
		t.expect(sent[1].key == "hideKites" and sent[1].value == true, "toggle sends")
		fire(find(p.root, "Rowsfx"):FindFirstChild("Down"), "Activated")
		t.expect(sent[2].key == "sfx" and type(sent[2].value) == "number", "slider steps send")
	end)

	t.test("reset camera fires the callback, never a setting", function()
		local sent, resets = {}, {}
		local p = mount(sent, resets)
		fire(find(p.root, "RowresetCamera"), "Activated")
		t.expect(#resets == 1 and #sent == 0, "action only")
	end)
end
