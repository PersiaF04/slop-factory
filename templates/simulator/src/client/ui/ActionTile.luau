--!strict
-- ActionTile (#1206): one tile of the right-hand action stack. A cream paper card lifted on a
-- kraft shadow, with its shared/Icons medallion over the label and a red dot in the top corner
-- that gives a count or "!" (shared/ActionStack.dot). It is built once per tile, never per
-- frame. A tap bumps the medallion and calls the handler, which only sends an intent.
--
--   local tile = ActionTile.new(deps, "quests", Rules.HUD_TEXT.quests, openQuests)
--   tile.wrap.Parent = block; tile.dot(3)

local ActionTile = {}

ActionTile.HUE = table.freeze({ -- each tile its own bright face (Persia, 12-27: "more life")
	shop = "#2fd35a",
	index = "#ff5fa8",
	session = "#ff9a1f",
	perks = "#14c4a0",
	friends = "#3d7bff",
	rebirth = "#ff4d5e",
	quests = "#8a5cff",
	journey = "#1fb3ff",
})
ActionTile.DOT = 0.42 -- the dot's side as a share of the tile's height
ActionTile.ICON = table.freeze({ top = 0.08, height = 0.5 }) -- the medallion, in tile Scale

export type Deps = {
	rbx: any,
	motion: any, -- env.motion: scale, press, tween, enabled
	theme: any, -- shared/Theme
	icons: any, -- shared/Icons
	iconArt: any, -- client/ui/IconArt
	rules: any, -- shared/ActionStack
	minText: number, -- the screen's smallest text size
	phone: boolean?,
}

function ActionTile.new(d: Deps, name: string, text: string, onTap: () -> ()): any
	local r, theme, motion, tokens = d.rbx, d.theme, d.motion, d.theme.base
	local UDim2, Vector2 = r.UDim2, r.Vector2
	local function hex(token: string): any
		return r.Color3.fromHex(tokens[token])
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	local function round(parent: any, full: boolean?)
		local radius = if full then r.UDim.new(1, 0) else r.UDim.new(0, theme.radius.small)
		inst("UICorner", { CornerRadius = radius }, parent)
	end
	local order = assert(table.find(d.rules.ORDER, name), `ActionTile: no tile {name}`)

	local wrap = inst("Frame", { Name = name, BackgroundTransparency = 1 }, nil)
	local shadow = inst("Frame", {
		Name = "Shadow",
		Position = UDim2.new(0, 0, 0, theme.stroke.bold), -- device-check: ignore (the card lifts off its kraft)
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex("kraft"),
	}, wrap)
	round(shadow)
	local face = inst("TextButton", {
		Name = "Face",
		Text = "",
		AutoButtonColor = false,
		Selectable = true, -- gamepad selection reaches every tile
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = if ActionTile.HUE[name]
			then r.Color3.fromHex(ActionTile.HUE[name])
			else hex("paper"),
	}, wrap)
	round(face)
	if ActionTile.HUE[name] then
		shadow.BackgroundColor3 =
			r.Color3.fromHex(ActionTile.HUE[name]):Lerp(r.Color3.new(0, 0, 0), 0.45)
		local g = inst("UIGradient", { Rotation = 90 }, face)
		g.Color = r.ColorSequence.new(r.Color3.new(1, 1, 1), r.Color3.fromRGB(215, 215, 215))
	end
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, face)
	local rim = inst("UIStroke", {
		ApplyStrokeMode = r.Enum.ApplyStrokeMode.Border,
		Color = hex("ink"),
		Thickness = theme.stroke.regular,
	}, face)
	local icon = d.iconArt.new({ rbx = r, motion = motion, theme = theme }, d.icons.menu(name))
	icon.frame.AnchorPoint = r.Vector2.new(0.5, 0)
	icon.frame.Position = UDim2.fromScale(0.5, ActionTile.ICON.top) -- device-check: ignore (inside the tile)
	icon.frame.Size = UDim2.fromScale(0.9, ActionTile.ICON.height)
	icon.frame.Parent = face
	local label = inst("TextLabel", {
		Name = "Label",
		Text = text,
		BackgroundTransparency = 1,
		AnchorPoint = r.Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.9), -- device-check: ignore (inside the tile)
		Size = UDim2.fromScale(0.94, 0.34),
		FontFace = theme.font("label", r.Font, r.Enum),
		TextSize = math.max(theme.size("label", d.phone), d.minText),
		TextTruncate = r.Enum.TextTruncate.AtEnd,
		TextColor3 = if ActionTile.HUE[name]
			then r.Color3.new(1, 1, 1)
			else r.Color3.fromHex(theme.textOn(tokens, "paper")),
	}, face)
	if ActionTile.HUE[name] then
		inst("UIStroke", { Color = hex("ink"), Thickness = 1.5 }, label)
	end
	inst("UITextSizeConstraint", { MinTextSize = d.minText }, label)
	local dot = inst("TextLabel", {
		Name = "Dot",
		Visible = false,
		AnchorPoint = r.Vector2.new(1, 0), -- inside the corner: never cut at the screen edge
		Position = UDim2.new(1, -3, 0, 3), -- device-check: ignore (in the tile's corner)
		Size = UDim2.fromScale(ActionTile.DOT, ActionTile.DOT),
		SizeConstraint = r.Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = hex("close"),
		FontFace = theme.font("number", r.Font, r.Enum),
		TextSize = math.max(theme.size("number", true), d.minText),
		TextColor3 = r.Color3.new(1, 1, 1), -- white, the lighter weight, like the Shop's count
		ZIndex = 4,
	}, wrap)
	dot.FontFace = r.Font.new(dot.FontFace.Family, r.Enum.FontWeight.Medium)
	round(dot, true)
	inst("UIStroke", { Color = hex("ink"), Thickness = theme.stroke.regular }, dot)

	local tile: any = { name = name, order = order, wrap = wrap, face = face, rim = rim }
	tile.button, tile.icon, tile.label = face, icon, label
	local shown: string? = nil
	function tile.dot(value: number | boolean | nil)
		local now = d.rules.dot(value)
		if now and now ~= shown then
			motion.scale(dot, "pulse") -- a new or bigger count pops in
		end
		shown, dot.Text, dot.Visible = now, now or "", now ~= nil
	end
	face.Activated:Connect(function()
		icon.bump()
		onTap()
	end)
	tile.unpress = motion.press(face, wrap)
	return tile
end

return table.freeze(ActionTile)
