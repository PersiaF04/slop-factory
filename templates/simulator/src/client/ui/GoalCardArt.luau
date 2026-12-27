--!strict
-- GoalCardArt (#1178): the chrome of one paper task card on the Goals board, built once per
-- pooled slot. A paper face on a kraft under-sheet; a round medallion with GoalCardArt.CUTS
-- paper-cut shapes that paint() lays out from shared/GoalIcons (original art, no emoji or
-- images); the goal, a bar, a chip, a 44 pt Go button and a tilted Done! stamp. GoalCard
-- styles them per state.
local GoalCardArt = {}

GoalCardArt.HEIGHT = 76 -- px at UIScale 1: a 44 pt Go button under its 20 px chip, plus the sheet
GoalCardArt.TILT = -12 -- degrees the Done! stamp lands at
GoalCardArt.CUTS = 4 -- the most shapes a GoalIcons medallion holds
-- The goal and its bar take 0.74 of the card's width (from 72 px in), and the chip, Go and the
-- stamp take the right 0.24. The literals stay in place so the device gate can read the Scale.

export type Env = { rbx: any, theme: any, phone: boolean? }

-- The card's parts: root, face, edge, medal, cuts, corners, title, fill, chip, go, stamp.
function GoalCardArt.build(env: Env, text: any): any
	local rbx, Theme = env.rbx, env.theme
	local tokens, UDim2, Enum = Theme.base, rbx.UDim2, rbx.Enum
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local function make(class: string, parent: any, props: { [string]: any }): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	-- Round a part's corners (`full`: a pill or disc) and give it an outline of `ink` or a token.
	local function skin(
		parent: any,
		radius: number,
		full: boolean?,
		weight: string?,
		tone: string?
	): any
		if weight then
			make(
				"UIStroke",
				parent,
				{ Color = hex(tone or "ink"), Thickness = Theme.stroke[weight] }
			)
		end
		return make(
			"UICorner",
			parent,
			{ CornerRadius = rbx.UDim.new(if full then 1 else 0, radius) }
		)
	end
	local function label(role: string, parent: any, props: { [string]: any }): any
		props.BackgroundTransparency, props.TextColor3 = 1, props.TextColor3 or hex("ink")
		props.FontFace, props.TextSize =
			Theme.font(role, rbx.Font, Enum), Theme.size(role, env.phone)
		return make("TextLabel", parent, props)
	end

	local p: any = { cuts = {}, corners = {} }
	p.root = make("Frame", nil, {
		Name = "GoalCard",
		Size = UDim2.new(1, 0, 0, GoalCardArt.HEIGHT),
		BackgroundTransparency = 1,
		Visible = false,
	})
	make("Frame", p.root, {
		Name = "Shade",
		Size = UDim2.new(1, 0, 1, -4),
		Position = UDim2.new(0, 0, 0, 4), -- device-check: ignore (the under-sheet, inside a slot-placed card)
		BackgroundColor3 = hex("kraft"),
		BackgroundTransparency = 0.35,
	})
	local face = make(
		"Frame",
		p.root,
		{ Name = "Face", Size = UDim2.new(1, 0, 1, -4), BackgroundColor3 = hex("paper") }
	)
	p.face, p.edge =
		face, make("UIStroke", face, { Color = hex("ink"), Thickness = Theme.stroke.regular })
	skin(face, Theme.radius.small)
	p.medal = make("Frame", face, {
		Name = "Medal",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 36, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.fromScale(0.72, 0.72),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
	})
	skin(p.medal, 0, true, "regular")
	for i = 1, GoalCardArt.CUTS do
		local cut =
			make("Frame", p.medal, { Name = `Cut{i}`, AnchorPoint = rbx.Vector2.new(0.5, 0.5) })
		p.cuts[i], p.corners[i] = cut, skin(cut, 0)
	end
	p.title = label("label", face, {
		Name = "Title",
		Position = UDim2.new(0, 72, 0, 8), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.74, -82, 0, 34),
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local trough = make("Frame", face, {
		Name = "Bar",
		Position = UDim2.new(0, 72, 1, -24), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.74, -82, 0, 14),
		BackgroundColor3 = hex("kraft"),
	})
	skin(trough, 0, true, "hairline")
	p.fill = make(
		"Frame",
		trough,
		{ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = hex("accent") }
	)
	skin(p.fill, 0, true)
	p.chip = label("label", face, {
		Name = "Chip",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Size = UDim2.new(0.24, 0, 0, 20),
	})
	p.go = make("TextButton", face, {
		Name = "Go",
		AnchorPoint = rbx.Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -4), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.24, 0, 0, 44),
		BackgroundColor3 = hex("buy"),
		FontFace = Theme.font("label", rbx.Font, Enum),
		TextSize = Theme.size("label", env.phone),
		TextColor3 = rbx.Color3.fromHex(Theme.textOn(tokens, "buy")),
		Text = text.go,
	})
	skin(p.go, Theme.radius.small, false, "regular")
	p.go:FindFirstChildOfClass("UIStroke").ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- the edge, not the letters
	p.go.TextColor3 = rbx.Color3.new(1, 1, 1)
	p.go.FontFace = rbx.Font.new(p.go.FontFace.Family, Enum.FontWeight.Medium) -- lighter, white (Persia, 12-27)
	make("UISizeConstraint", p.go, { MinSize = rbx.Vector2.new(84, 44) }) -- a 44 pt tap on a 390 px phone
	p.stamp = label("heading", face, {
		Name = "Stamp",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.24, 8, 0, 44),
		Rotation = GoalCardArt.TILT,
		Text = text.done,
		TextColor3 = hex("close"),
	})
	skin(p.stamp, Theme.radius.small, false, "bold", "close")
	p.stamp.UIStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- the ring, not the letters
	return p
end

-- Cut a kind's medallion: its token and shapes; unused cuts hide.
function GoalCardArt.paint(env: Env, parts: any, icons: any, kind: string)
	local rbx, tokens = env.rbx, env.theme.base
	parts.medal.BackgroundColor3 = rbx.Color3.fromHex(tokens[icons.TONE[kind] or "skyDeep"])
	local shapes = icons.shapes(kind)
	for i, cut in parts.cuts do
		local shape = shapes[i]
		cut.Visible = shape ~= nil
		if shape then
			cut.Position = rbx.UDim2.fromScale(shape.x, shape.y) -- device-check: ignore (a medallion cut, inside a slot-placed card)
			cut.Size = rbx.UDim2.fromScale(shape.w, shape.h) -- device-check: ignore (a medallion cut, inside a slot-placed card)
			cut.Rotation, cut.BackgroundColor3 = shape.r, rbx.Color3.fromHex(tokens[shape.tone])
			parts.corners[i].CornerRadius = rbx.UDim.new(if shape.round then 1 else 0, 0)
		end
	end
end

return table.freeze(GoalCardArt)
