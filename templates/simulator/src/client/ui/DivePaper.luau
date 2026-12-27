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

return DivePaper
