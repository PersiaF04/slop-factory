--!strict
-- KiteButton (#1136): a paper kite menu button: a diamond sail with two spars, a bow and the label
-- below. The hit area fills the slot, never under 44x44, and never moves: Motion.press squashes
-- only the Art wrapper (0.94 press, 1.05 hover, from GuiState: mouse, touch and gamepad alike),
-- snapping under reduced motion or Effects Lite. Built once, never per frame.
--
--   local k = KiteButton.new(deps, { name = "Shop", text = Rules.MENU_TEXT.shop, onTap = open })
--   k.paint(hue); k.wrap.Parent = gui; k.flutter(os.clock(), wind)

local KiteButton = {}

-- Slot-height fractions: the kite's centre and side (turned 45 degrees it ends at 0.58), label top.
KiteButton.KITE = table.freeze({ y = 0.3, size = 0.4, label = 0.62 })
KiteButton.LIFT = 0.35 -- how far the sail's top fades toward paper

export type Deps = {
	rbx: any, -- env.rbx: Instance, UDim2, UDim, Vector2, Color3, ColorSequence(Keypoint), Enum, Font
	motion: any, -- env.motion: press
	theme: any, -- shared/Theme
	sway: (seed: string, t: number, wind: number) -> number, -- PaperCraft.sway
	minText: number,
	phone: boolean?,
}

function KiteButton.new(d: Deps, opts: { name: string, text: string, onTap: () -> () }): any
	local r, theme, tokens = d.rbx, d.theme, d.theme.base
	local UDim2, Vector2, hex = r.UDim2, r.Vector2, r.Color3.fromHex
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	local centre = Vector2.new(0.5, 0.5)
	local wrap = inst("Frame", { Name = opts.name, BackgroundTransparency = 1 }, nil)
	local hit = inst("TextButton", {
		Name = "Hit",
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = true,
		AnchorPoint = centre,
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (in the kite)
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3, -- over the art, which never takes input
	}, wrap)
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, hit)
	local art = inst("Frame", {
		Name = "Art",
		BackgroundTransparency = 1,
		AnchorPoint = centre,
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (in the kite)
		Size = UDim2.fromScale(1, 1),
	}, wrap)
	local K = KiteButton.KITE
	local kite = inst("Frame", {
		Name = "Kite",
		BackgroundColor3 = hex(tokens.chalk), -- white under the gradient, which carries the hue
		BorderSizePixel = 0,
		AnchorPoint = centre,
		Rotation = 45,
		Position = UDim2.fromScale(0.5, K.y), -- device-check: ignore (in the kite)
		Size = UDim2.fromScale(K.size, K.size),
	}, art)
	inst("UIAspectRatioConstraint", {}, kite)
	inst("UICorner", { CornerRadius = r.UDim.new(0, theme.stroke.bold) }, kite)
	local grad = inst("UIGradient", { Rotation = 45 }, kite) -- top corner to bottom corner
	local ink = hex(tokens.ink)
	inst("UIStroke", { Color = ink, Thickness = theme.stroke.regular }, kite)
	-- The spars, in the square's own frame: the spine corner to corner, the cross a third down.
	for _, s in { { 0.5, 1.414, 45 }, { 1 / 3, 0.943, -45 } } do
		inst("Frame", {
			Name = "Spar",
			BackgroundColor3 = ink,
			BorderSizePixel = 0,
			AnchorPoint = centre,
			Rotation = s[3],
			Position = UDim2.fromScale(s[1], s[1]), -- device-check: ignore (in the kite)
			Size = UDim2.fromScale(s[2], 0) + UDim2.fromOffset(0, theme.stroke.hairline), -- device-check: ignore (in the kite)
		}, kite)
	end
	local bow = inst("Frame", {
		Name = "Bow",
		BorderSizePixel = 0,
		AnchorPoint = centre,
		Rotation = 45,
		Position = UDim2.fromScale(0.5, K.y + K.size * 0.75), -- device-check: ignore (in the kite)
		Size = UDim2.fromScale(0.06, 0.06),
		SizeConstraint = r.Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = hex(tokens.accent),
	}, art)
	inst("UIStroke", { Color = ink, Thickness = theme.stroke.hairline }, bow)
	local label = inst("TextLabel", {
		Name = "Label",
		Text = opts.text,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, K.label), -- device-check: ignore (in the kite)
		Size = UDim2.fromScale(1, 1 - K.label),
		FontFace = theme.font("label", r.Font, r.Enum),
		TextScaled = true,
		TextColor3 = hex(tokens.chalk),
	}, art)
	inst("UITextSizeConstraint", {
		MinTextSize = d.minText,
		MaxTextSize = theme.size("heading", d.phone),
	}, label)
	inst("UIStroke", { Color = ink, Thickness = theme.stroke.regular }, label)

	local k: any = { wrap = wrap, button = hit, art = art, kite = kite, label = label }
	function k.paint(h: string)
		local stop = r.ColorSequenceKeypoint
		grad.Color = r.ColorSequence.new({
			stop.new(0, hex(theme.mix(h, tokens.paper, KiteButton.LIFT))),
			stop.new(1, hex(h)),
		})
	end
	function k.flutter(t: number, wind: number)
		kite.Rotation = 45 + d.sway(opts.name, t, wind)
	end
	local tap = hit.Activated:Connect(opts.onTap)
	local unpress = d.motion.press(hit, art)
	function k.destroy()
		tap:Disconnect()
		unpress()
		wrap:Destroy()
	end
	k.paint(tokens.accent)
	return k
end

return table.freeze(KiteButton)
