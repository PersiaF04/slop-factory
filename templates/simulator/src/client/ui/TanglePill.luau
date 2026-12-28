--!strict
-- TanglePill (#1756 T3, #1827): the outbound duel invite pill. Tapping another player's
-- kite (T2 wires the raycast) shows a small "Duel?" pill over it, positioned through the
-- `at` dep. Tapping the pill fires `invite(userId)` and it becomes "Waiting…" with a ring
-- draining INVITE_TTL seconds. Intents only; the server owns the match.
--
--   pill.duel({ id = 7, name = "Sky Ace" }) -- a kite was tapped
--   pill.clear()                          -- hides it

local TanglePill = {}

TanglePill.TEXT = table.freeze({
	duel = "Duel?",
	waiting = "Waiting…",
})

function TanglePill.mount(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, TanglePill.TEXT
	local Vector2 = rbx.Vector2
	local pill = rbx.Instance.new("TextButton")
	pill.Name, pill.Text, pill.Visible, pill.AutoButtonColor = "DuelPill", "", false, false
	pill.AnchorPoint = rbx.Vector2.new(0.5, 1)
	pill.Size = rbx.UDim2.fromScale(0.16, 0.05) -- device-check: ignore (the pill sizes inside its slot)
	pill.BackgroundColor3, pill.BackgroundTransparency = rbx.Color3.fromHex(Theme.base.paper), 0
	local corner = rbx.Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = rbx.UDim.new(0, Theme.radius.small), pill
	local floor = rbx.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), pill
	local label = rbx.Instance.new("TextLabel")
	label.Name, label.Size = "Text", rbx.UDim2.fromScale(1, 1) -- device-check: ignore (fills the pill)
	label.BackgroundTransparency, label.TextStrokeTransparency = 1, 1
	label.TextColor3 = rbx.Color3.fromHex(Theme.base.ink)
	label.FontFace = Theme.font("label", rbx.Font, rbx.Enum)
	label.TextSize = Theme.size("label", d.phone)
	local fit = rbx.Instance.new("UITextSizeConstraint")
	fit.MinTextSize, fit.Parent = 14, label
	label.Parent = pill
	pill.Parent = d.layer
	local ring = d.ring(pill)
	local target: any = nil

	-- A kite was tapped: the "Duel?" pill over that player, once (it doesn't chase).
	local api: any = { pill = pill }
	function api.duel(player: any)
		target = player
		label.Text, pill.Visible = text.duel, true
		ring.stop()
		if d.at then
			local s = d.at(player)
			pill.Position = rbx.UDim2.fromScale(s.x, s.y) -- device-check: ignore (world-anchored over the kite)
		end
	end
	pill.Activated:Connect(function()
		if target then
			d.invite(target.id)
			label.Text = text.waiting
			ring.drain(S.INVITE_TTL)
			target = nil
		end
	end)
	function api.clear()
		pill.Visible, target = false, nil
		ring.stop()
	end
	return api
end

return TanglePill
