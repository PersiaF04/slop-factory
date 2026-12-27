--!strict
-- The Critter Defence run strip (#1611 Part 4): a paper card under the goal line naming the
-- wave on an ink chip, the shared lives and the player's run Breeze beside it, and the GO
-- early-call chip counting down while the build clock runs. DefenceSync drives it through
-- `bar.render(state)`; every number is the server's. Built once; a sync only retextures.
-- Hidden until the player joins a run.
local DefenceHud = {}

function DefenceHud.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function round(gui: any, r: number, edge: number?): any -- corners, and an ink edge
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, gui)
		return edge and new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, gui)
	end
	local function label(props: { [string]: any }, parent: any): any
		props.BackgroundTransparency = 1
		props.FontFace, props.TextSize =
			Theme.font("body", rbx.Font, rbx.Enum), Theme.size("body", d.phone)
		props.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		return new("TextLabel", props, parent)
	end
	local root =
		new("Frame", { Name = "DefenceBar", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	new("UISizeConstraint", { MinSize = Vector2.new(52, 52) }, root) -- room for the 44 pt GO chip
	local card -- a cream card on the kraft sheet peeking 4 px under it, as every paper surface
	for i, tone in { "kraft", "paper" } do
		card = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		round(card, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
	end
	-- The wave chip on the left, ink like the boss bar's clock chip.
	local chip = new("Frame", {
		Name = "Chip",
		Size = UDim2.fromScale(0.26, 0.62),
		Position = UDim2.fromScale(0.03, 0.19), -- device-check: ignore (a row inside the slot-placed card)
		BackgroundColor3 = hex(tokens.ink),
	}, card)
	round(chip, Theme.radius.small)
	local wave = new("TextLabel", {
		Name = "Wave",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(tokens.chalk),
	}, chip)
	local line = label({
		Name = "Line",
		Size = UDim2.fromScale(0.42, 1),
		Position = UDim2.fromScale(0.32, 0), -- device-check: ignore (a row inside the slot-placed card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
	}, card)
	local go = new("TextButton", {
		Name = "Go",
		Size = UDim2.fromScale(0.22, 0.8),
		Position = UDim2.fromScale(0.755, 0.1), -- device-check: ignore (the GO chip's corner of the card)
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(tokens.ink),
		Text = d.text.go,
		Visible = false,
	}, card)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, go)
	round(go, Theme.radius.small, Theme.stroke.regular)
	d.tap(go, d.send) -- Activated (touch, click, pad)
	local api = {}
	function api.render(state: any)
		-- Only a player in the run sees its strip: DefenceSync reaches everyone, and a run
		-- someone else started showed "Wave 1 · Lives 20" across every hub player's screen.
		if not state or not d.joined() then
			root.Visible = false -- not in the run
			return
		end
		root.Visible = true
		if state.phase == "done" then
			wave.Text = string.format(d.text.wave, state.wave)
			line.Text = if state.lives > 0 then d.text.done else d.text.lost
			go.Visible = false
		else
			wave.Text = string.format(
				d.text.wave,
				if state.phase == "build" then state.cleared + 1 else state.wave
			)
			local breeze = state.breeze and state.breeze[d.me] or 0
			line.Text = string.format(d.text.line, state.lives, d.fmt(math.floor(breeze)))
			go.Visible = state.phase == "build"
			if go.Visible and (state.left or 0) > 0 then
				go.Text = string.format(d.text.count, math.ceil(state.left))
			else
				go.Text = d.text.go
			end
		end
	end
	return api
end

return DefenceHud
