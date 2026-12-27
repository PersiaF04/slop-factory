--!strict
-- CloseStyle: every close button in the game looks like the Shop's (Persia, 12-27): a 44 px
-- red square, an ink outline on its edge, a bold white X with an ink edge. watch() styles
-- each GuiButton named Close under a root, now and as it appears.
--
--   CloseStyle.watch(playerGui)

local CloseStyle = {}

CloseStyle.FACE = "#ff4d5e"
CloseStyle.INK = "#1e223c"
CloseStyle.FONT = "rbxasset://fonts/families/FredokaOne.json"

function CloseStyle.apply(b: GuiButton)
	if b:GetAttribute("CloseStyled") then
		return
	end
	b:SetAttribute("CloseStyled", true)
	b.Size = UDim2.fromScale(0, 0) -- the floor below sizes it: a 44 pt square, no bigger
	b.BackgroundColor3, b.BackgroundTransparency = Color3.fromHex(CloseStyle.FACE), 0
	for _, c in b:GetChildren() do
		if
			c:IsA("UIStroke")
			or c:IsA("UIGradient")
			or c:IsA("UISizeConstraint")
			or c:IsA("UIPadding")
		then
			c:Destroy()
		elseif c:IsA("GuiObject") then
			c.Visible = false -- an old face, shadow or label
		end
	end
	local floor = Instance.new("UISizeConstraint")
	floor.MinSize, floor.MaxSize, floor.Parent = Vector2.new(44, 44), Vector2.new(44, 44), b
	local corner = b:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), b
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = Color3.fromHex(CloseStyle.INK), 2.5
	edge.ApplyStrokeMode, edge.Parent = Enum.ApplyStrokeMode.Border, b
	if b:IsA("TextButton") then
		b.Text, b.TextScaled, b.TextSize = "X", false, 28
		b.FontFace = Font.new(CloseStyle.FONT, Enum.FontWeight.Bold)
		b.TextColor3, b.TextStrokeTransparency = Color3.new(1, 1, 1), 0
		b.TextStrokeColor3 = Color3.fromHex(CloseStyle.INK)
	end
end

function CloseStyle.watch(root: Instance)
	local function try(d: Instance)
		if d.Name == "Close" and d:IsA("GuiButton") then
			CloseStyle.apply(d)
		end
	end
	for _, d in root:GetDescendants() do
		try(d)
	end
	root.DescendantAdded:Connect(try)
end

return CloseStyle
