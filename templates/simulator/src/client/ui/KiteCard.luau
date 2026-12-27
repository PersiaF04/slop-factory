--!strict
-- One Kite Locker cell (#1191): a paper card with the kite's paper-cut medallion, its name and a
-- status ribbon in words (Flying, Fly It, Outgrown, Locked), never colour alone. A locked kite
-- sits under a kraft veil with a cut-paper padlock. Built once and repainted, so a refresh
-- creates nothing. `look` is the pure part a spec checks.
--
--   local card = KiteCard.new(env, grid, 1, phone, function(entry) select(entry) end)
--   card.paint(entry, selected)

local KiteCard = {}

export type Look = {
	face: string, -- the card's fill token
	ribbon: string, -- the ribbon's fill token
	ribbonInk: string, -- "#rrggbb" that reads on it at >= 4.5:1
	status: string,
	veiled: boolean, -- the kraft veil and padlock
}

-- `tokens` is Theme.base (or an event theme), `T` the Theme module, `text` KiteLocker.TEXT.
function KiteCard.look(T: any, tokens: any, entry: any, text: any): Look
	local ribbon, status = "ink", text.locked
	if entry.flying then
		ribbon, status = "buy", text.flying
	elseif entry.outgrown then
		ribbon, status = "kraft", text.outgrown
	elseif entry.owned then
		ribbon, status = "accent", text.equip
	end
	return {
		face = if entry.owned then "paper" else "kraft",
		ribbon = ribbon,
		ribbonInk = T.textOn(tokens, ribbon),
		status = status,
		veiled = not entry.owned,
	}
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function column(parent: Instance, padding: number)
	new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, padding),
	}, parent)
end

-- env: { theme = the Theme module, tokens = Theme.base, motion, art = IconArt's env, iconArt,
-- icons = shared/Icons, text = KiteLocker.TEXT }.
function KiteCard.new(env: any, parent: Instance, order: number, phone: boolean, tap: (any) -> ())
	local T, base = env.theme, env.tokens
	local button =
		new("TextButton", { LayoutOrder = order, Text = "", AutoButtonColor = false }, parent)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, button)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, button) -- the touch floor
	local edge = new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, button)
	column(button, 4)
	local holder = new("Frame", {
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 0.56),
		BackgroundTransparency = 1,
	}, button)
	local icon = env.iconArt.new(env.art, env.icons.ART.journey)
	icon.frame.Size, icon.frame.Parent = UDim2.fromScale(1, 1), holder
	local veil = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 20 }, holder)
	veil.BackgroundColor3, veil.BackgroundTransparency = Color3.fromHex(base.kraft), 0.3
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, veil)
	column(veil, -2)
	local shackle = new("Frame", { LayoutOrder = 1, Size = UDim2.fromScale(0.2, 0.22) }, veil)
	shackle.BackgroundTransparency, shackle.ZIndex = 1, 21
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shackle)
	new("UIStroke", { Thickness = T.stroke.bold, Color = Color3.fromHex(base.ink) }, shackle)
	local lock = new("Frame", { LayoutOrder = 2, Size = UDim2.fromScale(0.34, 0.26) }, veil)
	lock.BackgroundColor3, lock.ZIndex = Color3.fromHex(base.premium), 21
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small / 2) }, lock)
	new("UIStroke", { Thickness = T.stroke.regular, Color = Color3.fromHex(base.ink) }, lock)
	local name = new("TextLabel", {
		LayoutOrder = 2,
		Size = UDim2.new(1, -8, 0.18, 0),
		BackgroundTransparency = 1,
		FontFace = T.font("label", Font, Enum),
		TextSize = T.size("label", phone),
		TextColor3 = Color3.fromHex(base.ink),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, button)
	local ribbon = new("TextLabel", {
		LayoutOrder = 3,
		Size = UDim2.new(0.9, 0, 0.2, 0),
		FontFace = T.font("label", Font, Enum),
		TextSize = T.size("label", true), -- the smaller size, still >= 14
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ribbon)
	new("UIStroke", { Color = Color3.fromHex(base.ink) }, ribbon)

	local shown: any = nil
	env.motion.press(button)
	button.Activated:Connect(function()
		if shown then
			tap(shown)
		end
	end)

	local card = { button = button }
	function card.paint(entry: any, selected: boolean)
		local look = KiteCard.look(T, base, entry, env.text)
		local was = shown and shown.key == entry.key and button:GetAttribute("Selected")
		shown, button.Visible = entry, true
		button.BackgroundColor3 = Color3.fromHex(base[look.face])
		edge.Color = Color3.fromHex(if selected then base.accent else base.ink)
		edge.Thickness = T.stroke[if selected then "bold" else "regular"]
		veil.Visible, name.Text = look.veiled, entry.name
		ribbon.Text, ribbon.TextColor3 = look.status, Color3.fromHex(look.ribbonInk)
		ribbon.BackgroundColor3 = Color3.fromHex(base[look.ribbon])
		button:SetAttribute("Selected", selected)
		if selected and not was then
			icon.bump() -- the picked kite gives a little paper hop (gated: it just sits)
		end
	end
	function card.hide()
		shown, button.Visible = nil, false
	end
	return card
end

return KiteCard
