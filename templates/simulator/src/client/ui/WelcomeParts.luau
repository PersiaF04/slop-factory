--!strict
-- WelcomeParts (#1187, part of #1175): the welcome-back card's paper pieces, on the Theme
-- tokens. text() is fixed-size type (chalk display type in a thick ink outline), stamp() the
-- gold paper x2 seal tipped on the number row's right edge, button() the green claim tab.
-- Built once by WelcomeCard; nothing here moves (WelcomeCard drives Motion).
--
--   local P = WelcomeParts.new({ rbx = rbx, theme = Tokens, phone = phone })
--   local label = P.text(body, "label", ink, 2); local seal, x2 = P.stamp(row)
--   local claim = P.button(body, 5)
local WelcomeParts = {}

-- The seal's tilt, degrees: a stamp pressed on at an angle, never square to the card.
WelcomeParts.TILT = -14

function WelcomeParts.new(env: { rbx: any, theme: any, phone: boolean? })
	local rbx, Theme = env.rbx, env.theme
	local t, UDim2, Vector2 = Theme.base, rbx.UDim2, rbx.Vector2
	local P = {}
	function P.new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function edge(parent: any, thickness: number)
		P.new("UIStroke", parent, {
			ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
			Color = rbx.Color3.fromHex(t.ink),
			Thickness = thickness,
		})
	end
	function P.text(parent: any, role: string, colour: string, order: number): any
		local label = P.new("TextLabel", parent, {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0.14),
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, env.phone),
			TextColor3 = rbx.Color3.fromHex(colour),
			LayoutOrder = order,
		})
		if colour == t.chalk then
			P.new(
				"UIStroke",
				label,
				{ Color = rbx.Color3.fromHex(t.ink), Thickness = Theme.stroke.bold }
			)
		end
		return label
	end
	-- The x2 seal, hidden until the card slams it on: the seal and its label.
	function P.stamp(row: any): (any, any)
		local seal = P.new("Frame", row, {
			Name = "Stamp",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5), -- device-check: ignore (pinned inside the number row)
			Size = UDim2.fromScale(0.9, 0.9),
			SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
			BackgroundColor3 = rbx.Color3.fromHex(t.premium),
			Rotation = WelcomeParts.TILT,
			Visible = false,
		})
		P.new("UICorner", seal, { CornerRadius = rbx.UDim.new(0.5, 0) })
		edge(seal, Theme.stroke.bold)
		local label = P.text(seal, "heading", t.chalk, 1)
		label.Size = UDim2.fromScale(1, 1)
		return seal, label
	end
	-- The claim tab: buy green, chalk heading type, at least a 44 pt target.
	function P.button(parent: any, order: number): any
		local button = P.new("TextButton", parent, {
			Name = "Claim",
			Size = UDim2.fromScale(0.7, 0.24),
			BackgroundColor3 = rbx.Color3.fromHex(t.buy),
			AutoButtonColor = false,
			FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
			TextSize = Theme.size("heading", env.phone),
			TextColor3 = rbx.Color3.fromHex(t.chalk),
			LayoutOrder = order,
		})
		P.new("UISizeConstraint", button, { MinSize = Vector2.new(44, 44) })
		P.new("UICorner", button, { CornerRadius = rbx.UDim.new(0, Theme.radius.small) })
		edge(button, Theme.stroke.regular)
		return button
	end
	return table.freeze(P)
end

return table.freeze(WelcomeParts)
