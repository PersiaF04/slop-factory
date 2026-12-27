--!strict
-- The tabbed Shop (#1176): a sticky strip of paper tabs (Upgrades, Eggs, Zones, Boosts) over
-- the Shop card's list, and one page per tab. Rules live in shared/ShopTabs; this only draws
-- them, and the server still decides every purchase. Built once in init.client.luau as env.shop:
--
--   env.shop = ShopPanel.mount(env, { list = shop, rules = ShopTabs, tokens = Tokens, Font = Font,
--     phone = Device.read().smallScreen, delay = task.delay, on = on })
--   -- on(inst, "Activated" or a property name, fn) connects the signal (a spec fires it).
--   env.shop.add(upgradeItem.row, "upgrade")      -- the row moves onto its tab's page
--   env.shop.add(odds, "odds", 3)                 -- a whole section, after the egg card

local ShopPanel = {}

ShopPanel.TAB_HEIGHT = 48 -- px: over the 44 pt touch floor

function ShopPanel.mount(env: any, o: any)
	local r, motion, tk, ShopTabs = env.rbx, env.motion, o.tokens, o.rules
	local UDim2 = r.UDim2
	local list = o.list
	local function hex(role: string)
		return r.Color3.fromHex(tk.base[role])
	end
	local pad = list:FindFirstChildOfClass("UIPadding")
	local top = pad.PaddingTop.Offset
	pad.PaddingTop = r.UDim.new(0, top + ShopPanel.TAB_HEIGHT + 10) -- rows start under the strip
	local strip = r.Instance.new("Frame")
	strip.Name, strip.ZIndex = "ShopTabs", 12
	-- Opaque in the card's own colour, so rows scroll away under it like a sticky header: the
	-- first filled ancestor (a sail's body is clear) or a #1134 PaperPanel face's image tint.
	strip.BackgroundColor3, strip.BorderSizePixel = hex("paper"), 0
	local card = list.Parent
	while card and card:IsA("GuiObject") do
		if card:IsA("ImageLabel") and card.Image ~= "" then
			strip.BackgroundColor3 = card.ImageColor3
			break
		elseif card.BackgroundTransparency < 1 then
			strip.BackgroundColor3 = card.BackgroundColor3
			break
		end
		card = card.Parent
	end
	strip.Size = UDim2.new(1, -26, 0, ShopPanel.TAB_HEIGHT + 6)
	strip.Position = UDim2.fromOffset(10, top) -- device-check: ignore (inside the slot-placed Shop card)
	local row = r.Instance.new("UIListLayout")
	row.FillDirection, row.Padding = r.Enum.FillDirection.Horizontal, r.UDim.new(0, 6)
	row.SortOrder, row.Parent = r.Enum.SortOrder.LayoutOrder, strip
	strip.Parent = list.Parent

	local shop = { tab = "upgrades" }
	local tabs: { [string]: any }, pages: { [string]: any } = {}, {}
	local function paintTabs()
		for name, b in tabs do
			local on = name == shop.tab
			b.BackgroundColor3 = hex(if on then "paper" else "kraft")
			b.TextColor3 = r.Color3.fromHex(tk.textOn(tk.base, if on then "paper" else "kraft"))
			pages[name].Visible = on
		end
	end
	function shop.show(name: string)
		if name ~= shop.tab then
			shop.tab = name
			list.CanvasPosition = r.Vector2.new(0, 0)
			motion.scale(pages[name], "open") -- the new page lands with a little bounce
			motion.scale(tabs[name], "pulse")
		end
		paintTabs()
	end
	for i, name in ShopTabs.TABS do
		local b = r.Instance.new("TextButton")
		b.Name, b.LayoutOrder, b.ZIndex, b.AutoButtonColor = name, i, 13, false
		b.Size = UDim2.new(0.25, -5, 0, 48) -- TAB_HEIGHT: over the 44 pt touch floor
		b.Text = ShopTabs.TEXT.tabs[name]
		b.FontFace, b.TextSize = tk.font("label", o.Font, r.Enum), tk.size("label", o.phone)
		b.TextWrapped = false
		local corner = r.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = r.UDim.new(0, tk.radius.small), b
		local edge = r.Instance.new("UIStroke") -- the cut edge of the paper tab
		edge.ApplyStrokeMode, edge.Color = r.Enum.ApplyStrokeMode.Border, hex("ink")
		edge.Thickness, edge.Parent = tk.stroke.regular, b
		b.Parent = strip
		motion.press(b)
		o.on(b, "Activated", function()
			shop.show(name)
		end)
		local page = r.Instance.new("Frame")
		page.Name, page.BackgroundTransparency = `{name}Page`, 1
		page.Size, page.AutomaticSize = UDim2.fromScale(1, 0), r.Enum.AutomaticSize.Y
		local stack = r.Instance.new("UIListLayout")
		stack.Padding, stack.SortOrder = r.UDim.new(0, 10), r.Enum.SortOrder.LayoutOrder
		stack.Parent, page.Parent = page, list
		tabs[name], pages[name] = b, page
	end

	-- Move a row (or a whole section) onto the page of the tab that sells `kind`; `order`
	-- overrides its LayoutOrder there.
	function shop.add(node: any, kind: string, order: number?)
		local tab = ShopTabs.tabOf(kind)
		node:SetAttribute("ShopTab", tab)
		node.Parent = pages[tab]
		node.LayoutOrder = order or node.LayoutOrder
	end

	paintTabs()
	return shop
end

return table.freeze(ShopPanel)
