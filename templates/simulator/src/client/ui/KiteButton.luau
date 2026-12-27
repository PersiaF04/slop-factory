--!strict
-- KiteButton (#1136): a paper kite menu button: a diamond sail with two spars, a bow and the label
-- below. The hit area fills the slot, never under 44x44, and never moves: Motion.press squashes
-- only the Art wrapper (0.94 press, 1.05 hover, from GuiState: mouse, touch and gamepad alike),
-- snapping under reduced motion or Effects Lite. Disabled, the sail greys toward its own luma
-- and its rim turns to dashes (shared/KiteSail). Built once, never per frame.
--
--   local k = KiteButton.new(deps, { name = "Shop", text = Rules.MENU_TEXT.shop, onTap = open })
--   k.paint(hue); k.wrap.Parent = gui; k.setEnabled(false); k.flutter(os.clock(), wind)

local KiteButton = {}

-- Slot-height fractions: the kite's centre and side (turned 45 degrees it ends at 0.58), label top.
KiteButton.KITE = table.freeze({ y = 0.3, size = 0.4, label = 0.62 })
KiteButton.LIFT = 0.35 -- how far the sail's top fades toward paper

export type Deps = {
	rbx: any, -- env.rbx: Instance, UDim2, UDim, Vector2, Color3, ColorSequence(Keypoint), Enum, Font
	motion: any, -- env.motion: press
	theme: any, -- shared/Theme
	sail: any, -- shared/KiteSail
	sway: (seed: string, t: number, wind: number) -> number, -- PaperCraft.sway
	minText: number,
	phone: boolean?,
}

function KiteButton.new(d: Deps, opts: { name: string, text: string, onTap: () -> () }): any
	local r, theme, sail, tokens = d.rbx, d.theme, d.sail, d.theme.base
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
	local rim = inst("UIStroke", { Color = ink, Thickness = theme.stroke.regular }, kite)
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
	local enabled, hue, dashes = true, tokens.accent, nil :: { any }?
	local function tone(h: string): any
		local c = hex(h)
		return if enabled then c else r.Color3.new(sail.grey(c.R, c.G, c.B, sail.GREY))
	end
	function k.paint(h: string)
		hue = h
		local stop = r.ColorSequenceKeypoint
		grad.Color = r.ColorSequence.new({
			stop.new(0, tone(theme.mix(h, tokens.paper, KiteButton.LIFT))),
			stop.new(1, tone(h)),
		})
		bow.BackgroundColor3 = tone(tokens.accent)
	end
	-- Off: no taps, no gamepad stop, a greyed sail, a dashed rim (built the first time) and a
	-- faded label. Motion rests a NonInteractable button, so it never squashes.
	function k.setEnabled(on: boolean)
		enabled = on
		hit.Interactable, hit.Active, hit.Selectable = on, on, on
		rim.Enabled, label.TextTransparency = on, if on then 0 else sail.FADE
		if not on and not dashes then
			local list, t = {}, theme.stroke.regular
			for _, dash in sail.dashes(sail.DASHES, sail.DASH) do
				local tx, ty = if dash.w == 0 then t else 0, if dash.h == 0 then t else 0
				table.insert(
					list,
					inst("Frame", {
						Name = "Dash",
						BackgroundColor3 = ink,
						BorderSizePixel = 0,
						AnchorPoint = centre,
						Position = UDim2.fromScale(dash.x, dash.y), -- device-check: ignore (in the kite)
						Size = UDim2.fromScale(dash.w, dash.h) + UDim2.fromOffset(tx, ty), -- device-check: ignore (in the kite)
					}, kite)
				)
			end
			dashes = list
		end
		for _, dash in (dashes or {}) :: { any } do
			dash.Visible = not on
		end
		k.paint(hue)
	end
	function k.flutter(t: number, wind: number)
		kite.Rotation = 45 + d.sway(opts.name, t, wind)
	end
	local tap = hit.Activated:Connect(function()
		if enabled then
			opts.onTap()
		end
	end)
	local unpress = d.motion.press(hit, art)
	function k.destroy()
		tap:Disconnect()
		unpress()
		wrap:Destroy()
	end
	k.paint(hue)
	return k
end

return table.freeze(KiteButton)
