-- Layers (#1133): the ScreenGuis back to front, full-bleed or safe-area inset, and the
-- panel size every menu card shares.
local Layers = require("../templates/simulator/src/client/ui/Layers")

local Enum = {
	ZIndexBehavior = { Sibling = "Sibling" },
	ScreenInsets = {
		None = "None",
		CoreUISafeInsets = "CoreUISafeInsets",
		TopbarSafeInsets = "TopbarSafeInsets",
	},
}
local function new(class: string): any
	return { ClassName = class }
end
local rbx = { Instance = { new = new } }

return function(t)
	t.test("seven layers back to front, by DisplayOrder", function()
		local layers = Layers.new({ Instance = rbx.Instance, Enum = Enum })
		local last = -math.huge
		for i, gui in layers.each() do
			t.expect(gui.ClassName == "ScreenGui", "a ScreenGui")
			t.expect(gui.Name == "Simulator" .. Layers.ORDER[i], `named {gui.Name}`)
			t.expect(gui.DisplayOrder > last, `{gui.Name} draws over the layer below`)
			t.expect(
				gui.ResetOnSpawn == false and gui.ZIndexBehavior == "Sibling",
				"kept on respawn"
			)
			last = gui.DisplayOrder
		end
		t.expect(Layers.ORDER[1] == "Background" and Layers.ORDER[7] == "Transition", "order")
		t.expect(layers.get("HUD") == layers.each()[2], "get by name")
		t.expect(layers.get("HUD").DisplayOrder == 0, "the HUD keeps the framework guis' order")
		t.expect(not pcall(layers.get, "Popups"), "an unknown layer fails loudly")
	end)

	t.test("Background and Transition bleed full screen; the rest stay in the safe area", function()
		local layers = Layers.new({ Instance = rbx.Instance, Enum = Enum })
		for _, name in { "Background", "Transition" } do
			local gui = layers.get(name)
			t.expect(gui.ScreenInsets == "None" and gui.IgnoreGuiInset == nil, name)
		end
		for _, name in { "HUD", "Game", "Panels", "FX" } do
			t.expect(layers.get(name).ScreenInsets == "CoreUISafeInsets", `{name} is inset`)
		end
		t.expect(
			layers.get("Topbar").ScreenInsets == "TopbarSafeInsets",
			"the top row draws in the Roblox strip"
		)
	end)

	t.test("topbar() reads GuiService.TopbarInset live, never a constant", function()
		local gs = { TopbarInset = { Height = 58 } }
		local layers = Layers.new({ Instance = rbx.Instance, Enum = Enum, guiService = gs })
		t.expect(layers.topbar() == 58, "the inset's height")
		gs.TopbarInset = { Height = 36 }
		t.expect(layers.topbar() == 36, "follows a change")
		t.expect(
			Layers.new({ Instance = rbx.Instance, Enum = Enum }).topbar() == 0,
			"no GuiService"
		)
	end)

	t.test("mount parents every layer; panels are 0.92 of the safe area, 520 px max", function()
		local layers = Layers.new({ Instance = rbx.Instance, Enum = Enum, prefix = "Kite" })
		local into = {}
		layers.mount(into)
		for _, gui in layers.each() do
			t.expect(gui.Parent == into and gui.Name:sub(1, 4) == "Kite", gui.Name)
		end
		t.expect(Layers.PANEL.scale == 0.92 and Layers.PANEL.max == 520, "panel size")
		t.expect(Layers.MIN_TOUCH >= 44, "touch floor")
	end)
end
