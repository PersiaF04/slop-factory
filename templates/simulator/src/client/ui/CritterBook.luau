--!strict
-- Critter Index book (#1177, laid out again for #1562; virtualised grid for #1756): a page per
-- zone inside a menu card. On top, under the card's title, a header: the whole collection's
-- found/total over its bar. Below it, the filters: a sideways strip of zone tabs (gold-edged
-- once complete) and the page's completion reward chip (the server pays it, shared/CritterIndex),
-- then a rarity-sorted grid of CritterSlot cards. The grid is virtualised: a pool of slots
-- covers only the rows inside the body's scroll window (one row buffered each side) and repaints
-- on scroll, so a long page scrolls as cheaply as a short one. White text wears a thin ink
-- outline (shared/TextInk), ink only on paper. Tabs are built once; a refresh or a page turn
-- only repaints them. Mount it on a list() card and connect InventorySync to book.refresh.

local CritterSlot = require("./CritterSlot")

local CritterBook = {}

-- Grid geometry: the cell's px height per device, the px gap, and the fallback viewport height
-- spec fakes use (AbsoluteSize exists only in a real place).
CritterBook.CELL = table.freeze({ phone = 124, wide = 148 })
CritterBook.GAP = 8
CritterBook.VIEW = 480
-- The grid's canvas offset under fakes: the body's 6 px top pad, the 48/14/56/36 px strips and
-- four 8 px layout gaps; AbsolutePosition corrects it in a real place.
CritterBook.TOP = 6 + 48 + 14 + 56 + 36 + 4 * CritterBook.GAP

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
	models: any?, -- ReplicatedStorage.PetMeshes, for a found slot's still portrait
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
	local slotEnv = {
		theme = Tokens,
		motion = env.motion,
		cue = env.rarityCue,
		fx = env.fx,
		models = deps.models,
	}
	local tap = deps.tap or function(b: any, fn: () -> ())
		b.Activated:Connect(fn)
	end
	local base, phone, TEXT = Tokens.base, deps.phone, CritterIndex.TEXT
	local pages, shown, tabs = CritterIndex.pages(deps.config, {}), 1, {}
	local pool = {} :: { any }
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

	-- The grid is a canvas-tall frame the pooled slots sit on at row offsets (no layout object).
	local grid = new("Frame", {
		LayoutOrder = 5,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
	}, deps.body)
	local cols, cellW = if phone then 3 else 4, if phone then 0.31 else 0.23
	local rowH = (if phone then CritterBook.CELL.phone else CritterBook.CELL.wide) + CritterBook.GAP
	local x0 = (1 - (cols * cellW + (cols - 1) * 0.02)) / 2 -- the centred row's left edge
	local cell = UDim2.new(cellW, 0, 0, rowH - CritterBook.GAP)

	local function scrollY(): number -- the body's canvas y; fakes leave it unset
		local pos = deps.body.CanvasPosition
		return if pos then pos.Y else 0
	end
	local function viewH(): number -- the viewport's px height; fakes use VIEW
		local ok, size = pcall(function(): any
			return deps.body.AbsoluteSize
		end)
		return if ok and size and size.Y > 0 then size.Y else CritterBook.VIEW
	end
	local function gridTop(): number -- the grid's canvas offset
		local ok, top = pcall(function(): any
			return grid.AbsolutePosition.Y - deps.body.AbsolutePosition.Y
		end)
		return if ok and type(top) == "number" then top + scrollY() else CritterBook.TOP
	end

	local function tapped(entry: any)
		return deps.pick and deps.pick(entry, pages[shown])
	end

	-- The pool covers the rows in the scroll window plus one buffered above and below; scrolls
	-- and page turns repaint it, never rebuild it.
	local function repaint()
		local entries = pages[shown].entries
		local rows = math.ceil(#entries / cols)
		grid.Size = UDim2.new(1, 0, 0, rows * rowH)
		local y = scrollY() - gridTop()
		local first = math.max(0, y // rowH - 1)
		local last = math.min(rows - 1, (y + viewH()) // rowH + 1)
		local want = math.max(0, (last - first + 1) * cols)
		while #pool < want do
			pool[#pool + 1] = Slot.new(slotEnv, grid, #pool + 1, phone, tapped)
		end
		for i = 1, want do
			local idx, slot = first * cols + i, pool[i]
			local entry = entries[idx]
			if entry then
				slot.button.Size = cell
				slot.button.Position =
					UDim2.new( -- device-check: ignore (canvas px rows; the cell's width is scale)
						x0 + ((idx - 1) % cols) * (cellW + 0.02),
						0,
						0,
						(idx - 1) // cols * rowH
					)
				slot.paint(entry, deps.colour(entry.rarity), TEXT.unknown)
			else
				slot.hide()
			end
		end
		for i = want + 1, #pool do
			pool[i].hide()
		end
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
		repaint()
	end

	local book = {}
	-- Redraw from the server's inventory copy (InventorySync); the book has no remotes.
	function book.refresh(inventory: any)
		pages = CritterIndex.pages(deps.config, inventory)
		draw()
	end
	-- A scroll repaints the pool's window; specs (no property signals) drive book.pan instead.
	pcall(function()
		deps.body:GetPropertyChangedSignal("CanvasPosition"):Connect(repaint)
	end)
	function book.pan(y: number)
		pcall(function()
			deps.body.CanvasPosition = Vector2.new(0, y)
		end)
		repaint()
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
