--!strict
-- One Critter Index slot (#1177, redrawn for #1562): a card framed and tinted in its rarity's
-- colour. A found critter sits on a light rarity-tinted card: a round rarity-coloured portrait
-- with its white initial, its name in ink, and a ribbon with the rarity's word (never colour
-- alone). An undiscovered critter is an ink silhouette marked "?" on a deep sky card, named
-- "???". White text always wears a thin ink outline (shared/TextInk). Built once, then
-- repainted per page, so turning pages creates nothing. `look` is the pure part a spec checks.
--
--   local slot = CritterSlot.new(env, grid, 1, phone, function(entry) openDetail(entry) end)
--   slot.paint(entry, RewardFx.rarityColour(rarities, entry.rarity), TEXT.unknown)

local CritterSlot = {}

CritterSlot.OUTLINE = 1.5 -- px: white text's ink outline (shared/TextInk.OUTLINE)
CritterSlot.DULL = 48 -- a rarity colour whose channels spread less than this is grey
CritterSlot.LIVELY = "#3fcf8e" -- what a grey rarity colour reads as here: a bright mint

export type Look = {
	frame: string, -- the card's edge and the ribbon: the rarity colour, never grey
	face: string, -- the card: a light rarity tint when found, deep sky blue when not
	disc: string, -- the portrait's fill
	ring: string, -- the portrait's ring
	mark: string, -- the portrait's letter, or "?" (white, outlined)
	name: string,
	nameInk: string, -- ink on the light card, chalk (outlined) on the deep one
	nameEdge: number, -- the name's outline: 0 on the light card
	count: string, -- "x3" for duplicates, else empty
}

-- The rarity colour the Index shows: a grey one (the commonest) turns lively mint.
function CritterSlot.tone(hex: string): string
	local r, g, b =
		tonumber(hex:sub(2, 3), 16) :: number,
		tonumber(hex:sub(4, 5), 16) :: number,
		tonumber(hex:sub(6, 7), 16) :: number
	return if math.max(r, g, b) - math.min(r, g, b) < CritterSlot.DULL
		then CritterSlot.LIVELY
		else hex
end

-- Colours and text for an entry; `tokens` is the Theme module, `rarity` its "#rrggbb".
function CritterSlot.look(tokens: any, entry: any, rarity: string, unknown: string): Look
	local base, found = tokens.base, entry.found
	local frame = CritterSlot.tone(rarity)
	return {
		frame = frame,
		face = if found then tokens.mix(frame, base.paper, 0.88) else base.skyDeep,
		disc = if found then tokens.mix(frame, base.paper, 0.78) else base.ink,
		ring = if found then tokens.mix(frame, base.ink, 0.3) else frame,
		mark = if found then string.upper(string.sub(entry.name, 1, 1)) else "?",
		name = if found then entry.name else unknown,
		nameInk = if found then base.ink else base.chalk,
		nameEdge = if found then 0 else CritterSlot.OUTLINE,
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
	local function text(
		role: string,
		small: boolean,
		props: { [string]: any },
		into: Instance
	): (any, any)
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.FontFace = T.font(role, Font, Enum)
		props.TextSize = T.size(role, small or phone)
		props.TextColor3 = Color3.fromHex(base.chalk) -- white with a thin ink outline (TextInk)
		local label = new("TextLabel", props, into)
		local edge = { Color = Color3.fromHex(base.ink), Thickness = CritterSlot.OUTLINE }
		return label, new("UIStroke", edge, label)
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
	local name, nameEdge = text("body", true, {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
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
	}, button)
	count.Position = UDim2.fromScale(1, 0) -- device-check: ignore (the x2 tag in its card's corner)
	local slot: any = { button = button }
	env.motion.press(button, face) -- the face squashes, the 44 pt+ hit area stays put
	button.Activated:Connect(function()
		if slot.entry then
			tap(slot.entry)
		end
	end)

	local thumb: any = nil
	local thumbId: string? = nil
	local function dropThumb()
		if thumb then
			thumb:ClearAllChildren()
			env.fx.release(thumb)
			thumb = nil
		end
		thumbId, mark.Visible = nil, true
	end
	-- The mesh the hatch reveal uses, held still in one small portrait. A busy pool keeps the
	-- initial as the fallback instead of dropping the cell's readability.
	local function showThumb(id: string): boolean
		if thumbId == id then
			mark.Visible = false
			return true
		end
		dropThumb()
		local source = env.fx and env.models and env.models:FindFirstChild(id)
		if not (source and source:IsA("Model")) then
			return false
		end
		local frame = env.fx.lease("critterViewport")
		if not frame then
			return false
		end
		frame:ClearAllChildren()
		frame.Size, frame.BackgroundTransparency, frame.Parent = UDim2.fromScale(1, 1), 1, disc
		local world = Instance.new("WorldModel")
		world.Parent = frame
		local model = source:Clone()
		model.Parent = world
		local pivot, size = model:GetBoundingBox()
		local camera = Instance.new("Camera")
		camera.Parent, frame.CurrentCamera = frame, camera
		local away = math.max(size.X, size.Y, size.Z) * 1.55
		camera.CFrame =
			CFrame.lookAt(pivot.Position + Vector3.new(0, away * 0.28, -away), pivot.Position)
		thumb, thumbId, mark.Visible = frame, id, false
		return true
	end

	-- Repaint for an entry; a critter found since the last paint bumps once.
	function slot.paint(entry: any, rarity: string, unknown: string)
		local was = slot.entry
		local look = CritterSlot.look(T, entry, rarity, unknown)
		slot.entry, button.Visible = entry, true
		button.BackgroundColor3 = Color3.fromHex(look.frame)
		face.BackgroundColor3 = Color3.fromHex(look.face)
		disc.BackgroundColor3, ring.Color = Color3.fromHex(look.disc), Color3.fromHex(look.ring)
		mark.Text, name.Text, count.Text = look.mark, look.name, look.count
		name.TextColor3 = Color3.fromHex(look.nameInk)
		nameEdge.Enabled, nameEdge.Thickness = look.nameEdge > 0, look.nameEdge
		ribbon.Text, ribbon.BackgroundColor3 = entry.rarity, Color3.fromHex(look.frame)
		if env.cue then -- colour-blind cues: stripes on the disc, the medallion on the ribbon
			env.cue.stamp(disc, entry.rarity, { radius = UDim.new(0.5, 0) })
			env.cue.stamp(ribbon, entry.rarity, { icon = true, pattern = false })
		end
		if entry.found then
			showThumb(entry.id)
		else
			dropThumb()
		end
		if was and was.id == entry.id and entry.found and not was.found then
			env.motion.scale(face, "pulse")
		end
	end
	function slot.hide()
		dropThumb()
		slot.entry, button.Visible = nil, false
	end
	return slot
end

return CritterSlot
