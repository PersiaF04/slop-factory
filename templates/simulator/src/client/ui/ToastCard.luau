--!strict
-- ToastCard (#1202, part of the #1175 UI upgrade): one paper card of the HUD's toast stack.
-- A cream paper face with an ink outline and a soft drop shadow, the toast's colour on a tab
-- down its left edge and the message in ink beside it. The whole card is the tap target (at
-- least 44 pt). Built once and restyled by paint(): client/ui/Toasts pools these.
--
--   local card = ToastCard.new(env, slotFrame, 1)       -- env: rbx, theme, phone
--   ToastCard.paint(env, card, { text = "Daily: +50", colour = "#3fbf5a" }, 1)
local ToastCard = {}

export type Card = { hit: any, depth: any, face: any, tab: any, label: any }

function ToastCard.new(env: any, parent: any, i: number): Card
	local rbx, Theme = env.rbx, env.theme
	local UDim2, Vector2, Enum, hex = rbx.UDim2, rbx.Vector2, rbx.Enum, rbx.Color3.fromHex
	local ink = hex(Theme.base.ink)
	local function make(class: string, at: any, props: { [string]: any }): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		if class == "Frame" then
			local round = rbx.Instance.new("UICorner")
			round.CornerRadius, round.Parent = rbx.UDim.new(0, Theme.radius.small), o
		end
		o.Parent = at
		return o
	end
	local hit = make("TextButton", parent, {
		Name = `Toast{i}`,
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Selectable = false, -- a gamepad's selection stays on the menus; toasts time out
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	make("UISizeConstraint", hit, { MinSize = Vector2.new(44, 44) }) -- the 44 pt tap
	local depth = make("UIScale", hit, { Name = "Depth" })
	make("Frame", hit, {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 3), -- device-check: ignore (the shadow, inside the card)
		BackgroundColor3 = ink,
		BackgroundTransparency = 0.75,
	})
	local face = make("Frame", hit, { Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	make("UIStroke", face, { Color = ink, Thickness = Theme.stroke.regular })
	local tab = make("Frame", face, { Name = "Tab", Size = UDim2.new(0, 10, 1, 0) })
	local label = make("TextLabel", face, {
		Name = "Text",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(18, 0), -- device-check: ignore (text past the tab, in the card)
		Size = UDim2.new(1, -26, 1, 0),
		FontFace = Theme.font("label", rbx.Font, Enum),
		TextSize = Theme.size("label", env.phone),
		TextColor3 = ink,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return { hit = hit, depth = depth, face = face, tab = tab, label = label }
end

-- Show `toast` at `rank` (1 is on top): waiting cards sit a shade deeper in the kraft, their
-- text hidden so the deck reads as clean paper edges.
function ToastCard.paint(
	env: any,
	card: Card,
	toast: { text: string, colour: string? },
	rank: number
)
	local Theme, hex = env.theme, env.rbx.Color3.fromHex
	card.label.Text = toast.text
	card.label.TextTransparency = if rank == 1 then 0 else 1
	card.tab.BackgroundColor3 = hex(toast.colour or Theme.base.accent)
	card.face.BackgroundColor3 =
		hex(Theme.mix(Theme.base.paper, Theme.base.kraft, 0.2 * (rank - 1)))
	card.hit.ZIndex = 10 - rank
end

return ToastCard
