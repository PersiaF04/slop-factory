--!strict
-- One Critter Index slot (#1177): a paper card framed in its rarity's colour, a round portrait
-- with a bold rarity ring, the name, and a ribbon with the rarity's word (never colour alone).
-- An undiscovered critter is an ink silhouette marked "?" and named "???". Built once, then
-- repainted per page, so turning pages creates nothing. `look` is the pure part a spec checks.
--
--   local slot = CritterSlot.new(env, grid, 1, phone, function(entry) openDetail(entry) end)
--   slot.paint(entry, RewardFx.rarityColour(rarities, entry.rarity), TEXT.unknown)

local CritterSlot = {}

export type Look = {
	frame: string, -- the card's edge: the rarity colour
	disc: string, -- the portrait's fill
	ring: string, -- the portrait's ring
	mark: string, -- the portrait's letter, or "?"
	markInk: string,
	name: string,
	ribbonInk: string, -- ink or chalk, whichever reads on the rarity colour
	count: string, -- "x3" for duplicates, else empty
}

-- Colours and text for an entry; `tokens` is the Theme module, `rarity` its "#rrggbb".
function CritterSlot.look(tokens: any, entry: any, rarity: string, unknown: string): Look
	local base, found = tokens.base, entry.found
	return {
		frame = rarity,
		disc = if found then tokens.mix(rarity, base.paper, 0.45) else base.ink,
		ring = if found then rarity else tokens.mix(base.ink, base.chalk, 0.25),
		mark = if found then string.upper(string.sub(entry.name, 1, 1)) else "?",
		markInk = if found then base.ink else base.chalk,
		name = if found then entry.name else unknown,
		ribbonInk = if tokens.contrast(base.ink, rarity)
				>= tokens.contrast(base.chalk, rarity)
			then base.ink
			else base.chalk,
		count = if entry.count > 1 then `x{entry.count}` else "",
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

-- env: { theme = the Theme module, motion = env.motion, cue = env.rarityCue? (#1196) }.
function CritterSlot.new(
	env: any,
	parent: Instance,
	order: number,
	phone: boolean,
	tap: (any) -> ()
)
	local T, base = env.theme, env.theme.base
	local function text(role: string, small: boolean, props: { [string]: any }, into: Instance): any
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.FontFace = T.font(role, Font, Enum)
		props.TextSize = T.size(role, small or phone)
		return new("TextLabel", props, into)
	end
	local button =
		new("TextButton", { LayoutOrder = order, Text = "", AutoButtonColor = false }, parent)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, button)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, button) -- the touch floor
	new("UIStroke", {
		Thickness = T.stroke.regular,
		Color = Color3.fromHex(base.ink),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, button)
	local pad = UDim.new(0, 5) -- the rarity colour shows as a 5 px frame round the face
	new(
		"UIPadding",
		{ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad },
		button
	)
	local face = new(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(base.paper) },
		button
	)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small - 3) }, face)
	new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 3),
	}, face)
	local disc = new("Frame", { LayoutOrder = 1, Size = UDim2.fromScale(0.62, 0.5) }, face)
	new("UIAspectRatioConstraint", {}, disc)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	local ring = new(
		"UIStroke",
		{ Thickness = T.stroke.bold, ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
		disc
	)
	local mark = text("heading", false, { Size = UDim2.fromScale(1, 1) }, disc)
	local name = text("body", true, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Color3.fromHex(base.ink),
	}, face)
	local ribbon = text(
		"label",
		true,
		{ LayoutOrder = 3, Size = UDim2.new(0.92, 0, 0, 18), BackgroundTransparency = 0 },
		face
	)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, ribbon)
	local count = text("label", true, {
		Size = UDim2.fromScale(0.4, 0.2),
		AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromHex(base.ink),
	}, button)
	count.Position = UDim2.fromScale(1, 0) -- device-check: ignore (the x2 tag in its card's corner)
	local slot: any = { button = button }
	env.motion.press(button, face) -- the face squashes, the 44 pt+ hit area stays put
	button.Activated:Connect(function()
		if slot.entry then
			tap(slot.entry)
		end
	end)

	-- Repaint for an entry; a critter found since the last paint bumps once.
	function slot.paint(entry: any, rarity: string, unknown: string)
		local was = slot.entry
		local look = CritterSlot.look(T, entry, rarity, unknown)
		slot.entry, button.Visible = entry, true
		button.BackgroundColor3 = Color3.fromHex(look.frame)
		disc.BackgroundColor3, ring.Color = Color3.fromHex(look.disc), Color3.fromHex(look.ring)
		mark.Text, mark.TextColor3 = look.mark, Color3.fromHex(look.markInk)
		name.Text, count.Text = look.name, look.count
		ribbon.Text, ribbon.BackgroundColor3 = entry.rarity, Color3.fromHex(rarity)
		ribbon.TextColor3 = Color3.fromHex(look.ribbonInk)
		if env.cue then -- colour-blind cues: stripes on the disc, the medallion on the ribbon
			env.cue.stamp(disc, entry.rarity, { radius = UDim.new(0.5, 0) })
			env.cue.stamp(ribbon, entry.rarity, { icon = true, pattern = false })
		end
		if was and was.id == entry.id and entry.found and not was.found then
			env.motion.scale(face, "pulse")
		end
	end
	function slot.hide()
		slot.entry, button.Visible = nil, false
	end
	return slot
end

return CritterSlot
