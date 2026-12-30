--!strict
-- The tabbed Shop (#1176): a sticky strip of paper tabs (Upgrades, Eggs, Zones, Boosts) over
-- the Shop card's list, one page per tab, a red badge counting what can be bought now on
-- each, and a scroll that settles on the nearest card. Rules live in shared/ShopTabs; this
-- only draws them, and the server still decides every purchase. Built once as env.shop:
--
--   env.shop = ShopPanel.mount(env, { list = shop, rules = ShopTabs, tokens = Tokens, Font = Font,
--     phone = Device.read().smallScreen, delay = task.delay, on = on })
--   -- on(inst, "Activated" or a property name, fn) connects the signal (a spec fires it).
--   env.shop.add(upgradeItem.row, "upgrade")      -- the row moves onto its tab's page
--   env.shop.add(odds, "odds", 3)                 -- a whole section, after the egg card
--   env.shop.mark(upgradeItem.row, "affordable")  -- the tab badges recount

local ShopPanel = {}

-- Each tab its own bright colour (Persia, 12-27: the shop needed life).
ShopPanel.HUE = table.freeze({
	upgrades = "#2fd35a",
	eggs = "#ff5fa8",
	zones = "#1fb3ff",
	boosts = "#ff9a1f",
})

ShopPanel.TAB_HEIGHT = 48 -- px: over the 44 pt touch floor
ShopPanel.SETTLE = 0.2 -- s a scroll must rest before it snaps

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
	local tabs: { [string]: any }, pages: { [string]: any }, badges: { [string]: any } = {}, {}, {}
	shop.tabs, shop.pages = tabs, pages -- read-only: the tour's hand points at a tab (#1213)
	local cards: { [any]: any } = {} -- card -> { tab, state }; an added node carries its tab as ShopTab
	local function paintTabs()
		for name, b in tabs do
			local on = name == shop.tab
			local hue = r.Color3.fromHex(ShopPanel.HUE[name] or "#8a5cff")
			b.BackgroundColor3 = hue -- every tab its full bright colour; chalk underlines the open one
			local line = b:FindFirstChild("TabLine")
			if line then
				line.Visible = on
			end
			b.BackgroundTransparency = if on then 0 else 0.12
			b.TextColor3 = r.Color3.new(1, 1, 1)
			if not b:FindFirstChild("Ink") then
				local s = r.Instance.new("UIStroke")
				s.Name, s.ApplyStrokeMode, s.Thickness =
					"Ink", r.Enum.ApplyStrokeMode.Contextual, 1.5
				s.Color, s.Parent = r.Color3.fromHex(tk.base.ink), b
			end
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
		local line = r.Instance.new("Frame") -- the chalk underline marking the open tab (#1756)
		line.Name, line.Visible, line.ZIndex = "TabLine", false, 14
		line.AnchorPoint = r.Vector2.new(0.5, 1)
		line.Position = UDim2.new(0.5, 0, 1, -4) -- device-check: ignore (under the tab's label)
		line.Size = UDim2.new(0.5, 0, 0, 4)
		line.BackgroundColor3, line.BorderSizePixel = hex("chalk"), 0
		local lineRound = r.Instance.new("UICorner")
		lineRound.CornerRadius, lineRound.Parent = r.UDim.new(1, 0), line
		line.Parent = b
		local badge = r.Instance.new("TextLabel")
		badge.Name, badge.Visible, badge.ZIndex = "Badge", false, 14
		badge.AnchorPoint, badge.Position = r.Vector2.new(0.5, 0.5), UDim2.new(1, -4, 0, 4) -- device-check: ignore (a corner badge on its tab)
		badge.Size = UDim2.fromOffset(24, 24) -- device-check: ignore (a badge, not a touch target)
		badge.BackgroundColor3, badge.TextColor3 = hex("close"), hex("chalk")
		badge.FontFace, badge.TextSize = tk.font("number", o.Font, r.Enum), tk.size("label", true)
		local round = r.Instance.new("UICorner")
		round.CornerRadius, round.Parent = r.UDim.new(1, 0), badge
		local ring = r.Instance.new("UIStroke")
		ring.Color, ring.Thickness, ring.Parent = hex("ink"), tk.stroke.hairline, badge
		badge.Parent, b.Parent = b, strip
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
		tabs[name], pages[name], badges[name] = b, page, badge
	end

	-- Move a row (or a whole section) onto the page of the tab that sells `kind`; `order`
	-- overrides its LayoutOrder there. Returns `node`.
	function shop.add(node: any, kind: string, order: number?): any
		local tab = ShopTabs.tabOf(kind)
		node:SetAttribute("ShopTab", tab)
		node.Parent = pages[tab]
		node.LayoutOrder = order or node.LayoutOrder
		return node
	end

	-- A card's new state: the badges recount what can be bought on each tab.
	function shop.mark(node: any, state: string)
		local at = node
		while at and not at:GetAttribute("ShopTab") do
			at = at.Parent -- a row inside an added section
		end
		cards[node] = { tab = if at then at:GetAttribute("ShopTab") else shop.tab, state = state }
		local all = {}
		for _, c in cards do
			table.insert(all, c)
		end
		local count = ShopTabs.badges(all)
		for name, badge in badges do
			badge.Visible, badge.Text = (count[name] or 0) > 0, tostring(count[name] or 0)
		end
	end

	-- A scroll at rest settles on the nearest card top, just under the strip.
	local settled, moves = true, 0
	local function snap()
		local y0 = list.AbsolutePosition.Y - list.CanvasPosition.Y + pad.PaddingTop.Offset
		local tops = {}
		local function collect(parent: any)
			for _, child in parent:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					if
						child:GetAttribute("ShopCard")
						or not child:FindFirstChildOfClass("UIListLayout")
					then
						table.insert(tops, child.AbsolutePosition.Y - y0)
					else
						collect(child) -- a section: its rows
					end
				end
			end
		end
		collect(pages[shop.tab])
		local max = list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y
		local y = ShopTabs.snap(list.CanvasPosition.Y, tops, max)
		if math.abs(y - list.CanvasPosition.Y) >= 1 then
			settled = false -- our own glide must not schedule another snap
			local glide = motion.tween(list, "fade", { CanvasPosition = r.Vector2.new(0, y) })
			if glide then
				glide.Completed:Once(function()
					settled = true
				end)
			else
				settled = true -- gated: it jumped there
			end
		end
	end
	o.on(list, "CanvasPosition", function()
		if not settled then
			return
		end
		moves += 1
		local mine = moves
		o.delay(ShopPanel.SETTLE, function()
			if mine == moves and settled then
				snap()
			end
		end)
	end)
	paintTabs()
	return shop
end

return table.freeze(ShopPanel)
