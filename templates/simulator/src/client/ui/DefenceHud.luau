--!strict
-- The Critter Defence run strip (#1611 Part 4a): a paper card naming the wave, the shared
-- lives and the player's run Breeze, with the GO early-call button while the build clock
-- runs. DefenceSync drives it through `bar.render(state)`; every number is the server's.
-- Built once; a sync only retextures. Hidden until the player joins a run.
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
	local function round(gui: any, r: number, edge: number?): any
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
	local card
	for i, tone in { "kraft", "paper" } do -- a cream card on its kraft sheet
		card = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		round(card, Theme.radius.large, if i == 2 then Theme.stroke.regular else nil)
	end
	local line = label({
		Name = "Line",
		Size = UDim2.fromScale(0.74, 1),
		Position = UDim2.fromScale(0.04, 0), -- device-check: ignore (a row inside the slot-placed card)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextColor3 = hex(tokens.ink),
	}, card)
	local go = new("TextButton", {
		Name = "Go",
		Size = UDim2.fromScale(0.2, 0.7),
		Position = UDim2.fromScale(0.76, 0.15), -- device-check: ignore (the GO chip's corner of the card)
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
			line.Text = if state.lives > 0 then d.text.done else d.text.lost
		else
			local wave = if state.phase == "build" then state.cleared + 1 else state.wave
			local breeze = state.breeze and state.breeze[d.me] or 0
			line.Text = string.format(d.text.line, wave, state.lives, math.floor(breeze))
		end
		go.Visible = state.phase == "build"
	end
	return api
end

return DefenceHud
