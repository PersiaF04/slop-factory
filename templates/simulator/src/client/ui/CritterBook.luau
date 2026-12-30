--!strict
-- Critter Index book (#1177, laid out again for #1562): a page per zone inside a menu card.
-- On top, under the card's title, a header: the whole collection's found/total over its bar.
-- Below it, the filters: a sideways strip of zone tabs (gold-edged once complete) and the
-- page's completion reward chip (the server pays it, shared/CritterIndex), then a grid of
-- CritterSlot cards. White text wears a thin ink outline (shared/TextInk), ink only on paper.
-- Tabs and slots are built once; a refresh or a page turn only repaints them. Mount it on a
-- list() card and connect InventorySync to book.refresh.

local CritterSlot = require("./CritterSlot")

local CritterBook = {}

export type Deps = {
	card: GuiObject, -- the menu card: the book opens with Motion's open
	body: ScrollingFrame, -- the card's list (a UIListLayout by LayoutOrder)
	config: any,
	phone: boolean,
	colour: (rarity: string) -> string, -- the rarity's "#rrggbb"
	pick: ((entry: any, page: any) -> ())?, -- a tapped slot (the detail page)
	tap: ((button: any, fn: () -> ()) -> ())?, -- binds Activated; Lune fakes record it
	index: any?, -- shared/CritterIndex, or a spec's injected copy
	tokens: any?, -- shared/Theme
	ink: any?, -- shared/TextInk
	slot: any?, -- ui/CritterSlot, or a spec's recording fake
}

-- The engine datatypes (env.rbx; specs pass @lune/roblox) and the shared modules land here when
-- mount runs, so the helpers below keep one name for both hosts.
local Instance: any, UDim2: any, UDim: any, Vector2: any, Color3: any, Enum: any, Font: any
local Tokens: any, TextInk: any, CritterIndex: any

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

-- A chip: its row's height, the text sets the width, an ink hairline round it (see paint).
local function chip(parent: Instance, order: number, phone: boolean, height: number): any
	local c = new("TextLabel", {
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, height),
		FontFace = Tokens.font("label", Font, Enum),
		TextSize = Tokens.size("label", phone),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, Tokens.radius.small) }, c)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, c)
	new(
		"UIStroke",
		{ Color = hex(Tokens.base.ink), ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		c
	)
	new("UIStroke", { Name = "Ink", Color = hex(Tokens.base.ink) }, c) -- the text's outline
	return c
end

-- A chip on `surface`: ink text on paper, else white text with TextInk's thin outline.
local function paint(c: any, surface: string)
	local fill = (Tokens.base :: any)[surface]
	local light = TextInk.decide(Tokens.base.ink, fill).outline == 0 -- a light card
	c.BackgroundColor3 = hex(fill)
	c.TextColor3 = hex(if light then Tokens.base.ink else Tokens.base.chalk)
	c.Ink.Enabled, c.Ink.Thickness = not light, TextInk.outlineFor(c.TextSize)
end

local function strip(parent: Instance, order: number, height: number, scrolls: boolean): any
	local f = new(if scrolls then "ScrollingFrame" else "Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
	}, parent)
	if scrolls then -- the zone tabs scroll sideways on a phone
		f.ScrollingDirection, f.ScrollBarThickness = Enum.ScrollingDirection.X, 4
		f.AutomaticCanvasSize, f.BorderSizePixel = Enum.AutomaticSize.X, 0
		f.CanvasSize = UDim2.new()
	end
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, f)
	return f
end

function CritterBook.mount(env: any, deps: Deps)
	local rbx = env.rbx -- spec fakes pass @lune/roblox; play passes the real globals
	Instance, UDim2, UDim, Vector2, Color3, Enum, Font =
		rbx.Instance, rbx.UDim2, rbx.UDim, rbx.Vector2, rbx.Color3, rbx.Enum, rbx.Font
	-- ReplicatedStorage.Simulator's modules load in play; specs inject every one through deps
	-- and never touch `game` (Luau's `or` short-circuits the require).
	CritterIndex = deps.index
		or require(game:GetService("ReplicatedStorage").Simulator.CritterIndex)
	Tokens = deps.tokens or require(game:GetService("ReplicatedStorage").Simulator.Theme)
	TextInk = deps.ink or require(game:GetService("ReplicatedStorage").Simulator.TextInk)
	local Slot = deps.slot or CritterSlot
	local slotEnv = { theme = Tokens, motion = env.motion, cue = env.rarityCue } -- cues: #1196
	local tap = deps.tap or function(b: any, fn: () -> ())
		b.Activated:Connect(fn)
	end
	local base, phone, TEXT = Tokens.base, deps.phone, CritterIndex.TEXT
	local pages, shown, slots, tabs = CritterIndex.pages(deps.config, {}), 1, {}, {}
	local draw: (turned: boolean?) -> ()

	local head = strip(deps.body, 1, 48, false) -- the header: the collection count
	local count = chip(head, 1, phone, 0.92)
	paint(count, "paper")
	local track = new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 14) }, deps.body)
	track.BackgroundColor3 = hex(base.sky)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, track)
	new("UIStroke", { Color = hex(base.ink) }, track)
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1) }, track)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)

	local tabRow = strip(deps.body, 3, 56, true) -- the filters, under the header
	for i in pages do
		local tab = chip(tabRow, i, phone, 0.86) -- 48 px of the 56 px strip: a 44 pt target
		local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), Text = "" }, tab)
		hit.BackgroundTransparency = 1
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, hit) -- the touch floor
		env.motion.press(hit, tab)
		tap(hit, function()
			if shown ~= i then
				shown = i
				draw(true)
			end
		end)
		tabs[i] = tab
	end
	local reward = chip(strip(deps.body, 4, 36, false), 1, phone, 0.9)

	local grid = new("Frame", {
		LayoutOrder = 5,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, deps.body)
	local cell = UDim2.new(0.31, 0, 0, 124) -- three across on a 390 px phone
	if not phone then
		cell = UDim2.new(0.23, 0, 0, 148) -- four on a tablet or desktop
	end
	new("UIGridLayout", {
		CellSize = cell,
		CellPadding = UDim2.new(0.02, 0, 0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, grid)
	local function tapped(entry: any)
		return deps.pick and deps.pick(entry, pages[shown])
	end

	function draw(turned: boolean?)
		local page = pages[shown]
		if turned then
			env.motion.open(grid) -- the new page springs in (gated: it just shows)
		end
		for i, p in pages do
			local on, tab = i == shown, tabs[i]
			tab.Text = `{p.name}  {string.format(TEXT.count, p.found, p.total)}`
			paint(tab, if on then "accent" else "kraft")
			local edge = tab:FindFirstChild("UIStroke") :: UIStroke -- the border, not the Ink
			edge.Color = hex(if p.complete then base.premium else base.ink)
			edge.Thickness = Tokens.stroke[if on or p.complete then "regular" else "hairline"]
		end
		local header = CritterIndex.header(pages)
		count.Text = header.text
		local bonus = CritterIndex.bonusText(deps.config)
		reward.Text = if page.gift
			then TEXT.gift
			elseif page.complete then `{TEXT.done}  {bonus}`
			else bonus
		paint(reward, if page.complete and not page.gift then "buy" else "skyDeep")
		fill.BackgroundColor3 = hex(if header.done then base.buy else base.accent)
		local goal = UDim2.fromScale(header.fill, 1)
		env.motion.tween(fill, "fade", { Size = goal }) -- the bar eases; gated, it just sets
		for i, entry in page.entries do
			slots[i] = slots[i] or Slot.new(slotEnv, grid, i, phone, tapped)
			slots[i].paint(entry, deps.colour(entry.rarity), TEXT.unknown)
		end
		for i = #page.entries + 1, #slots do
			slots[i].hide()
		end
	end

	local book = {}
	-- Redraw from the server's inventory copy (InventorySync); the book has no remotes.
	function book.refresh(inventory: any)
		pages = CritterIndex.pages(deps.config, inventory)
		draw()
	end
	pcall(function()
		deps.card:GetPropertyChangedSignal("Visible"):Connect(function()
			if deps.card.Visible then
				env.motion.open(deps.card)
			end
		end)
	end)
	draw()
	return book
end

return CritterBook
