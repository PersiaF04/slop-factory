--!strict
-- PaperPanel (#1134, the #1131 UI contract): the torn-paper card every menu draws on —
-- a darker offset sheet underneath for depth, a 9-slice torn-paper face (ScaleType Slice,
-- SliceCenter keeps the torn corners fixed while edges stretch), a faint fibre gradient,
-- an outer ink UIStroke plus a second inset light stroke for the cut edge.
--
--   local card, body, close = PaperPanel.new(env, { title = "Shop", image = Config.assets.paperPanel })
--   Fit.apply(card, Slots.panel); card.Parent = layers.get("Panels")
--
-- `card` is the slot-sized wrapper (transparent — Fit and UISizeConstraint live on it);
-- `panel.face` carries the paper face so callers tint `face.ImageColor3`/`BackgroundColor3`.
-- Without an uploaded image id the face falls back to the flat paper colour.

local PaperPanel = {}

-- The torn border of the generated 256x256 art (tools/factory/assets/png.luau): 48 px
-- corners stay fixed, the middle stretches.
PaperPanel.SLICE = { left = 48, top = 48, right = 208, bottom = 208 }
PaperPanel.SHADE_DROP = 8 -- px the under-sheet sits below the card at scale 1

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Rect/Color3/ColorSequence/Enum/Font
	theme: any, -- ReplicatedStorage.Simulator.Theme (tokens, font, size, stroke, radius)
	close: string, -- the close glyph from a string table (Rules.HUD_TEXT.close)
	phone: boolean?,
}

-- { title, image? } -> card (wrapper), body (content frame), close (the X button), face.
function PaperPanel.new(env: Env, opts: { title: string, image: any? }): (any, any, any, any)
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local card = inst("Frame", { Name = "PaperPanel", BackgroundTransparency = 1 })
	inst("Frame", {
		Name = "Shade",
		Position = UDim2.new(0, 0, 0, PaperPanel.SHADE_DROP), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.ink),
		BackgroundTransparency = 1, -- no drop sheet: it read as a stray strip (Persia, 12-27)
		BorderSizePixel = 0,
	}, card)
	local image = opts.image
	local face = inst("ImageLabel", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.paper), -- white since 12-27
		BackgroundTransparency = 0,
		Image = if image then `rbxassetid://{image}` else "",
		ScaleType = rbx.Enum.ScaleType.Slice,
		SliceCenter = rbx.Rect.new(
			PaperPanel.SLICE.left,
			PaperPanel.SLICE.top,
			PaperPanel.SLICE.right,
			PaperPanel.SLICE.bottom
		),
		BorderSizePixel = 0,
	}, card)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, face)
	local fibre = rbx.Instance.new("UIGradient")
	fibre.Name, fibre.Rotation = "Fibre", 25
	fibre.Rotation = 90
	fibre.Color = rbx.ColorSequence.new(rbx.Color3.new(1, 1, 1), rbx.Color3.fromRGB(228, 228, 236))
	fibre.Transparency = rbx.NumberSequence.new(0)
	fibre.Parent = face
	inst("UIStroke", {
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.regular,
	}, face)
	inst("UIStroke", {
		Color = rbx.Color3.fromHex(tokens.chalk),
		Thickness = Theme.stroke.hairline,
		Transparency = 0.5,
		ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
	}, face)
	inst("TextLabel", {
		Name = "Header",
		Position = UDim2.fromOffset(16, 10), -- device-check: ignore (chrome inside a slot-placed card)
		Size = UDim2.new(1, -96, 0, 44),
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", env.phone),
		TextColor3 = rbx.Color3.new(1, 1, 1),
		TextStrokeColor3 = rbx.Color3.fromHex(tokens.ink),
		TextStrokeTransparency = 0,
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		Text = opts.title,
	}, face)
	local close = inst("TextButton", {
		Name = "Close",
		AnchorPoint = rbx.Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10), -- device-check: ignore (chrome inside a slot-placed card)
		Size = UDim2.fromOffset(44, 44), -- device-check: ignore (a square, the 44 pt tap and no bigger)
		BackgroundColor3 = rbx.Color3.fromHex("#ff4d5e"),
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = 28,
		TextColor3 = rbx.Color3.new(1, 1, 1),
		TextStrokeColor3 = rbx.Color3.fromHex(tokens.ink),
		TextStrokeTransparency = 0,
		Text = env.close,
	}, face)
	inst("UISizeConstraint", { MinSize = rbx.Vector2.new(44, 44) }, close)
	inst("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, close)
	inst("UIStroke", {
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.regular,
		ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border, -- the button's outline, not the letter's
	}, close)
	local body = inst("Frame", {
		Name = "Body",
		Position = UDim2.new(0, 16, 0, 58), -- device-check: ignore (chrome inside a slot-placed card)
		Size = UDim2.new(1, -32, 1, -74),
		BackgroundTransparency = 1,
	}, face)
	return card, body, close, face
end

return table.freeze(PaperPanel)
