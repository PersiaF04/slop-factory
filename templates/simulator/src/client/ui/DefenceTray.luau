--!strict
-- The Critter Defence placement tray (#1611 redesign): a paper card at the bottom edge
-- holding the player's equipped critters — name over level and in-run cost. The controller
-- (client/DefencePlacement) owns the flow; the tray only draws and reports picks.
local DefenceTray = {}

DefenceTray.MAX_CARDS = 4 -- the row's width; the Placement context binds keys 1–4

function DefenceTray.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function round(gui: any, r: number, edge: number?): any -- corners, and an ink edge
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end
	local function label(role: string, props: { [string]: any }, parent: any): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font(role, rbx.Font, rbx.Enum), Theme.size(role, d.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return new("TextLabel", props, parent)
	end
	local root =
		new("Frame", { Name = "DefenceTray", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	local card -- a cream card on its kraft sheet, as every paper surface
	for i, tone in { "kraft", "paper" } do
		card = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
			Active = true, -- a tap on the paper must not reach the pads under it
		}, root)
		round(card, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
	end
	local title = label("label", {
		Name = "Title",
		Size = UDim2.fromScale(0.5, 0.27),
		Position = UDim2.fromScale(0.03, 0.05), -- device-check: ignore (inside the slot-placed card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(tokens.ink),
		Text = d.text.pick,
	}, card)
	local row = new("Frame", {
		Name = "Row",
		Size = UDim2.fromScale(0.56, 0.6),
		Position = UDim2.fromScale(0.03, 0.36), -- device-check: ignore (a row inside the slot-placed card)
		BackgroundTransparency = 1,
	}, card)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		Padding = rbx.UDim.new(0.02, 0),
	}, row)

	local api: any = { buttons = {}, cards = {}, index = 0, onPick = nil }
	local function chip(
		name: string,
		role: string,
		x: number,
		w: number,
		tone: string,
		text: string,
		fn: () -> ()
	): any
		local b = new("TextButton", {
			Name = name,
			Size = UDim2.fromScale(w, 0.6),
			Position = UDim2.fromScale(x, 0.36), -- device-check: ignore (a chip in the card's row band)
			BackgroundColor3 = hex(tokens[tone]),
			Text = text,
			Visible = false,
		}, card)
		b.FontFace, b.TextSize = Theme.font(role, rbx.Font, rbx.Enum), Theme.size(role, d.phone)
		b.TextColor3 = hex(tokens.ink)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b)
		round(b, Theme.radius.small, Theme.stroke.regular)
		d.tap(b, fn)
		return b
	end
	-- The touch lane's confirm / bail affordances; the controller replaces the stubs.
	-- Word labels, not glyphs: "✕" isn't in the font and rendered as a blank red button.
	local cancel = chip("Cancel", "label", 0.61, 0.15, "close", d.text.cancel, function()
		api.cancel()
	end)
	local place = chip("Place", "number", 0.77, 0.21, "accent", `✓ {d.text.place}`, function()
		api.confirm()
	end)
	local function paint()
		for i, tile in api.buttons do
			local edge = tile:FindFirstChildWhichIsA("UIStroke")
			if edge then
				edge.Thickness = if i == api.index then Theme.stroke.bold else Theme.stroke.hairline
			end
		end
	end
	-- cards: { { uid, name, level, cost } } — the first is picked by default.
	function api.show(cards: { any })
		for _, tile in row:GetChildren() do
			if tile:IsA("GuiObject") then
				tile:Destroy()
			end
		end
		table.clear(api.buttons)
		api.cards, api.index = {}, if #cards > 0 then 1 else 0
		if #cards == 0 then -- nothing equipped: the row says why and offers the fix
			label("body", {
				Name = "Empty",
				Size = UDim2.fromScale(if d.equip then 0.5 else 1, 1),
				TextColor3 = hex(tokens.ink),
				Text = d.text.empty,
			}, row)
			if d.equip then -- a tap opens the Critters panel (#1893 HD capture)
				local equip = new("TextButton", {
					Name = "Equip",
					Size = UDim2.fromScale(0.46, 1),
					BackgroundColor3 = hex(tokens.accent),
					Text = d.text.equip,
				}, row)
				equip.FontFace, equip.TextSize =
					Theme.font("label", rbx.Font, rbx.Enum), Theme.size("label", d.phone)
				equip.TextColor3 = hex(tokens.ink)
				new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, equip)
				round(equip, Theme.radius.small, Theme.stroke.regular)
				d.tap(equip, d.equip)
			end
		end
		for i, c in cards do
			if i > DefenceTray.MAX_CARDS then
				break
			end
			api.cards[i] = c
			local tile = new("TextButton", {
				Name = `Card{i}`,
				Size = UDim2.fromScale(0.23, 1),
				BackgroundColor3 = hex(tokens.paper),
				Text = "",
			}, row)
			new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, tile)
			round(tile, Theme.radius.small, Theme.stroke.hairline)
			-- Icon over the level-and-cost line — the card's species art, its number
			-- the price to build (the card's name lives in the header's pick).
			if d.icon then
				local icon = d.icon(c.id)
				icon.Name = "Icon"
				icon.Size = UDim2.fromScale(0.52, 0.5)
				icon.Position = UDim2.fromScale(0.24, 0.04) -- device-check: ignore (inside the tray card)
				icon.Parent = tile
			end
			local function line(name: string, role: string, y: number, h: number, text: string)
				label(role, {
					Name = name,
					Size = UDim2.fromScale(0.92, h),
					Position = UDim2.fromScale(0.04, y), -- device-check: ignore (inside the tray card)
					TextXAlignment = rbx.Enum.TextXAlignment.Left,
					TextColor3 = hex(tokens.ink),
					Text = text,
				}, tile)
			end
			line("Line", "label", 0.56, 0.4, string.format(d.text.level, c.level, c.cost))
			api.buttons[i] = tile
			local pick = i
			d.tap(tile, function()
				api.index = pick
				paint()
				if api.onPick then
					api.onPick(c.uid, pick)
				end
			end)
		end
		cancel.Visible = d.touch
		place.Visible = d.touch and #cards > 0 -- no Place chip on an empty row
		root.Visible = true
		paint()
	end
	function api.hide()
		root.Visible = false
	end
	function api.isOpen(): boolean
		return root.Visible
	end
	function api.selected(): any
		local c = api.cards[api.index]
		return c and c.uid
	end
	-- The device controls move the same selection the taps do.
	function api.index_(i: number)
		if api.cards[i] then
			api.index = i
			paint()
		end
	end
	function api.cycle(dir: number)
		if api.index > 0 then
			api.index_(((api.index - 1 + dir) % #api.cards) + 1)
		end
	end
	function api.confirm() end -- the controller replaces these
	function api.cancel() end
	-- The controller's control hint: "A to place", "Click to place".
	function api.hint(text: string)
		title.Text = text
	end
	return api
end

return DefenceTray
