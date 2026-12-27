--!strict
-- RebirthSheet (#1145): the art of the rebirth ceremony, built once: a full-bleed skip button
-- holding two paper halves (shading to kraft at the centre crease, as if they bend there),
-- the crease, and a face with the kicker, a double red stamp ring around the multiplier, the
-- line and the perk. Every colour, stroke, radius and type role comes from Theme; the halves
-- start folded open (height 0). client/ui/RebirthFold plays it.
--
--   local s = RebirthSheet.build(rbx, Theme, { phone = phone })
--   s.top.Size, s.number.Text = UDim2.fromScale(1, 0.5), "x3.5"
local RebirthSheet = {}

-- `rbx`: Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Font/Enum; `Theme`: shared/Theme.
function RebirthSheet.build(rbx: any, Theme: any, o: { phone: boolean?, tokens: any? })
	local UDim2, Vector2, C3 = rbx.UDim2, rbx.Vector2, rbx.Color3
	local t = o.tokens or Theme.base
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function text(parent: any, role: string, colour: string, order: number): any
		return new("TextLabel", parent, {
			BackgroundTransparency = 1,
			AutomaticSize = rbx.Enum.AutomaticSize.XY,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, o.phone),
			TextColor3 = C3.fromHex(colour),
			LayoutOrder = order,
		})
	end

	-- The whole screen is the skip target: an ImageButton (no stray text), full-bleed.
	local root = new("ImageButton", nil, {
		Name = "RebirthFold",
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	new("UISizeConstraint", root, { MinSize = Vector2.new(44, 44) }) -- a 44 pt tap to skip
	local sheet = new("Frame", root, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	-- A half: paper shading to kraft at the crease, as if it bends there.
	local function half(anchor: number): any
		local h = new("Frame", sheet, {
			AnchorPoint = Vector2.new(0.5, anchor),
			Position = UDim2.fromScale(0.5, anchor), -- device-check: ignore (a full-bleed edge)
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = C3.fromHex(t.paper),
			BorderSizePixel = 0,
		})
		new("UIGradient", h, {
			Rotation = if anchor == 0 then 90 else -90, -- toward the crease
			Color = rbx.ColorSequence.new(
				C3.fromHex(t.paper),
				C3.fromHex(Theme.mix(t.paper, t.kraft, 0.45))
			),
		})
		return h
	end
	local top, bottom = half(0), half(1)
	local crease = new("Frame", sheet, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (the centre crease)
		Size = UDim2.new(1, 0, 0, Theme.stroke.regular),
		BackgroundColor3 = C3.fromHex(t.kraft),
		BorderSizePixel = 0,
	})
	-- The face: kicker, stamp, line and perk, centred over the crease.
	local face = new("Frame", sheet, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	new("UIListLayout", face, {
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = rbx.UDim.new(0, 6),
	})
	local ink = Theme.textOn(t, "paper")
	local kicker = text(face, "heading", ink, 1)
	-- The stamp: a double red ring, its number the one short word allowed TextScaled.
	local stamp = new("Frame", face, {
		Size = UDim2.fromScale(0.36, 0.36), -- a square a third of the screen's height
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	})
	new("UICorner", stamp, { CornerRadius = rbx.UDim.new(0.5, 0) })
	new("UIStroke", stamp, { Color = C3.fromHex(t.close), Thickness = Theme.stroke.bold })
	local ring = new("Frame", stamp, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred in the stamp)
		Size = UDim2.fromScale(0.84, 0.84),
		BackgroundTransparency = 1,
	})
	new("UICorner", ring, { CornerRadius = rbx.UDim.new(0.5, 0) })
	new("UIStroke", ring, { Color = C3.fromHex(t.close), Thickness = Theme.stroke.regular })
	local number = text(ring, "heading", t.close, 1)
	number.AutomaticSize, number.Size = rbx.Enum.AutomaticSize.None, UDim2.fromScale(0.8, 0.5)
	number.AnchorPoint, number.TextScaled = Vector2.new(0.5, 0.5), true
	number.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the ring)
	new(
		"UITextSizeConstraint",
		number,
		{ MinTextSize = Theme.size("heading", o.phone), MaxTextSize = 96 }
	)
	local line = text(face, "label", ink, 3)
	local perk = text(face, "body", ink, 4)
	return {
		root = root,
		sheet = sheet,
		top = top,
		bottom = bottom,
		crease = crease,
		face = face,
		kicker = kicker,
		stamp = stamp,
		number = number,
		line = line,
		perk = perk,
	}
end

return table.freeze(RebirthSheet)
