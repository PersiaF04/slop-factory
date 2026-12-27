--!strict
-- Kite Dive's paper nodes (#1167): one maker for the dive UI on the shared Theme tokens, so the
-- meter, the Open kite button and the result card share a look and no colour or size is typed
-- by hand. A `surface` fills the node with that token and gives it a rounded ink outline; text
-- nodes get the label role at its fixed size (never under 14 on phones, no TextScaled) in
-- whichever of ink or chalk reads on the surface.
local DivePaper = {}

-- `deps` needs rbx (Instance, UDim, Color3, Enum, Font), Theme and phone().
function DivePaper.make(deps: any, class: string, parent: any, surface: string?): any
	local rbx, Theme = deps.rbx, deps.Theme
	local node, tokens = rbx.Instance.new(class), Theme.base
	if surface then
		node.BackgroundColor3 = rbx.Color3.fromHex(tokens[surface])
		local corner, stroke = rbx.Instance.new("UICorner"), rbx.Instance.new("UIStroke")
		corner.CornerRadius = rbx.UDim.new(0, Theme.radius.small)
		stroke.Thickness, stroke.Color = Theme.stroke.regular, rbx.Color3.fromHex(tokens.ink)
		stroke.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
		corner.Parent, stroke.Parent = node, node
	end
	if string.find(class, "^Text") then -- a label or a button
		node.FontFace = Theme.font("label", rbx.Font, rbx.Enum)
		node.TextSize, node.TextWrapped = Theme.size("label", deps.phone()), true
		node.TextColor3 = rbx.Color3.fromHex(Theme.textOn(tokens, surface or "ink"))
		node.BackgroundTransparency = if surface then 0 else 1
	end
	node.Parent = parent
	return node
end

DivePaper.BADGE = 48 -- the glide medallion's largest side, in pt

-- The glide medallion (#1199) stuck on `parent`: `at` is its anchor x and y, its spot on the
-- parent's left edge (y in Scale) and its side in parent heights. Needs iconArt, icons, motion.
function DivePaper.badge(deps: any, parent: any, at: { number }): any
	local rbx = deps.rbx
	local UDim2 = rbx.UDim2 -- the device checks read the bare name
	local art = { rbx = rbx, motion = deps.motion, theme = deps.Theme }
	local icon = deps.iconArt.new(art, deps.icons.ART.glide)
	local f, cap = icon.frame, rbx.Instance.new("UISizeConstraint")
	f.Name, f.ZIndex, f.AnchorPoint = "Glide", 3, rbx.Vector2.new(at[1], at[2])
	f.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY
	f.Size = UDim2.fromScale(at[4], at[4]) -- square, from the parent's height
	f.Position = UDim2.fromScale(0, at[3]) -- device-check: ignore (stuck on its card's edge)
	cap.MaxSize, cap.Parent = rbx.Vector2.new(DivePaper.BADGE, DivePaper.BADGE), f
	f.Parent = parent
	return icon
end

return DivePaper
