--!strict
-- One event chip (#1188, part of the #1175 UI upgrade), built once and reused by ChipStack:
-- a paper pill lifted off an offset ink shadow, with an ink rim (Theme tokens), and inside it
-- one row — a square seat for the event's medallion (its coin overhangs the chip's edge), the
-- label filling the middle and the timer on a pill tag on the right, cut from the medallion's
-- colour. Fixed label-role text, never TextScaled, 14 or more on a phone; only Scale and
-- the chip's own pixel caps, and it is placed through Slots.chips by the caller.
--
--   local chip = ChipCard.new({ rbx = env.rbx, theme = Theme, phone = small }, 1)

local ChipCard = {}

ChipCard.WIDTH = 220 -- px: the chip stops growing past a phone's width (tablet, desktop, TV)
ChipCard.SEAT = 26 -- px: the medallion's seat
ChipCard.TAG = 0.38 -- the timer tag's share of the chip, room for "1:02:03"

export type Chip = {
	chip: any, -- the Frame the caller places (Visible false until it shows)
	card: any, -- the paper sheet
	rim: any, -- its UIStroke
	seat: any, -- where the medallion sits
	label: any,
	tag: any,
	timer: any,
}

function ChipCard.new(d: any, i: number): Chip
	local rbx, theme = d.rbx, d.theme
	local UDim2, tokens = rbx.UDim2, theme.base
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function text(
		parent: any,
		props: { [string]: any }
	): any -- the label role, never TextScaled
		props.BackgroundTransparency, props.TextColor3 = 1, hex("ink")
		props.FontFace, props.TextSize =
			theme.font("label", rbx.Font, rbx.Enum), theme.size("label", d.phone)
		local label = new("TextLabel", props, parent)
		new("UITextSizeConstraint", { MinTextSize = 14 }, label)
		return label
	end
	local chip =
		new("Frame", { Name = `EventChip{i}`, BackgroundTransparency = 1, Visible = false }, nil)
	new("UISizeConstraint", { MaxSize = rbx.Vector2.new(ChipCard.WIDTH, math.huge) }, chip)
	local shadow = new("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.new(0, 0, 0, 3), -- device-check: ignore (the lifted sheet's drop)
		BackgroundColor3 = hex("ink"),
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
	}, chip)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, shadow)
	local card = new("Frame", { -- the paper sheet, a pill lifted off its ink shadow
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = hex("paper"),
		BorderSizePixel = 0,
	}, chip)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, card)
	local rim = new("UIStroke", { Color = hex("ink"), Thickness = theme.stroke.regular }, card)
	-- One row: the medallion (square, at most SEAT px), the label filling, the timer tag.
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		Padding = rbx.UDim.new(0, 4),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, card)
	new("UIPadding", { PaddingRight = rbx.UDim.new(0, 3) }, card)
	local seat = new(
		"Frame",
		{ Name = "Seat", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 },
		card
	)
	new("UIAspectRatioConstraint", {}, seat)
	new("UISizeConstraint", { MaxSize = rbx.Vector2.new(ChipCard.SEAT, ChipCard.SEAT) }, seat)
	local label = text(card, { Name = "Label", LayoutOrder = 2, Size = UDim2.fromScale(0, 1) })
	label.TextXAlignment, label.TextTruncate =
		rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
	new("UIFlexItem", { FlexMode = rbx.Enum.UIFlexMode.Fill }, label)
	local tag = new("Frame", { -- the timer tag, cut from the medallion's colour
		Name = "Tag",
		LayoutOrder = 3,
		Size = UDim2.new(ChipCard.TAG, 0, 1, -4),
		BorderSizePixel = 0,
	}, card)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, tag)
	new("UIStroke", { Color = hex("ink"), Thickness = theme.stroke.hairline }, tag)
	local timer = text(tag, { Name = "Timer", Size = UDim2.fromScale(1, 1) })
	timer.TextColor3 = hex("chalk")
	timer.FontFace = rbx.Font.new(timer.FontFace.Family, rbx.Enum.FontWeight.Medium) -- lighter, white
	new("UIStroke", { Color = hex("ink"), Thickness = theme.stroke.hairline }, timer)
	return {
		chip = chip,
		card = card,
		rim = rim,
		seat = seat,
		label = label,
		tag = tag,
		timer = timer,
	}
end

return table.freeze(ChipCard)
