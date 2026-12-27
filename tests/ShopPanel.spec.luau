-- ShopPanel (#1176): the tabbed Shop's strip, pages and badges, on real (unrendered) instances.
local ShopPanel = require("../templates/simulator/src/client/ui/ShopPanel")
local ShopTabs = require("../templates/simulator/src/shared/ShopTabs")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")

local function rig()
	local card = roblox.Instance.new("Frame")
	card.BackgroundColor3 = roblox.Color3.fromHex("#2d6a3e")
	local body = roblox.Instance.new("Frame") -- a sail's clear body
	body.BackgroundTransparency, body.Parent = 1, card
	local list = roblox.Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.Parent = 1, body
	local pad = roblox.Instance.new("UIPadding")
	pad.PaddingTop, pad.Parent = roblox.UDim.new(0, 44), list
	local taps, scaled = {}, {}
	local noop = function() end
	local shop = ShopPanel.mount({
		rbx = roblox,
		motion = {
			scale = function(gui, preset)
				table.insert(scaled, `{gui.Name}:{preset}`)
			end,
			press = noop,
			tween = noop,
		},
	}, {
		list = list,
		rules = ShopTabs,
		tokens = Theme,
		Font = roblox.Font,
		phone = true,
		delay = noop,
		on = function(inst, name, fn)
			if name == "Activated" then
				taps[inst.Name] = fn
			end
		end,
	})
	return shop, list, body, taps, scaled
end

return function(t)
	t.test("a strip of four 48 px tabs sits over the list, which starts under it", function()
		local _, list, body = rig()
		local strip = body:FindFirstChild("ShopTabs")
		t.expect(strip ~= nil, "the strip hangs in the card body")
		t.expect(
			strip.BackgroundColor3 == roblox.Color3.fromHex("#2d6a3e"),
			"opaque in card colour"
		)
		for i, name in ShopTabs.TABS do
			local tab = strip:FindFirstChild(name)
			t.expect(tab and tab.Text == ShopTabs.TEXT.tabs[name], `{name} tab named`)
			t.expect(tab.LayoutOrder == i and tab.Size.Y.Offset >= 44, `{name}: in order, tappable`)
			t.expect(tab.TextSize >= 14, `{name}: 14 pt or more on a phone`)
		end
		local pad = list:FindFirstChildOfClass("UIPadding")
		t.expect(pad.PaddingTop.Offset == 44 + ShopPanel.TAB_HEIGHT + 10, "rows start below")
	end)

	t.test("on a PaperPanel face the strip takes the image tint", function()
		local face = roblox.Instance.new("ImageLabel")
		face.Image, face.ImageColor3 = "rbxassetid://1", roblox.Color3.fromHex("#aa3355")
		face.BackgroundTransparency = 1
		local list = roblox.Instance.new("ScrollingFrame")
		list.Parent = face
		roblox.Instance.new("UIPadding").Parent = list
		local noop = function() end
		ShopPanel.mount(
			{ rbx = roblox, motion = { scale = noop, press = noop } },
			{ list = list, rules = ShopTabs, tokens = Theme, Font = roblox.Font, on = noop }
		)
		t.expect(face.ShopTabs.BackgroundColor3 == face.ImageColor3, "tinted like the face")
	end)

	t.test("rows move onto their tab's page and a tap switches pages", function()
		local shop, list, _, taps, scaled = rig()
		local zone, odds = roblox.Instance.new("Frame"), roblox.Instance.new("Frame")
		zone.Parent, odds.Parent = list, list
		shop.add(zone, "zone")
		shop.add(odds, "odds", 3)
		t.expect(zone.Parent.Name == "zonesPage" and odds.Parent.Name == "eggsPage")
		t.expect(odds.LayoutOrder == 3, "the order override")
		t.expect(shop.tab == "upgrades" and list.upgradesPage.Visible, "opens on Upgrades")
		taps.zones()
		t.expect(shop.tab == "zones" and list.zonesPage.Visible, "Zones shown")
		t.expect(not list.upgradesPage.Visible and not list.eggsPage.Visible, "one page at a time")
		t.expect(table.find(scaled, "zonesPage:open") ~= nil, "the page lands with Motion")
	end)
end
