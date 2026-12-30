--!strict
-- The Defence run's Quit (playtest, 12-30): a chip top-left while in a run and a confirm
-- card. Quit calls d.quit (DefenceQuit: the server ends the run as a respawn does and
-- walks them back to the hub); Stay closes the card.
local DefenceQuit = {}

function DefenceQuit.mount(d: any)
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
	local function button(name: string, text: string, fill: string, parent: any): any
		local b = new("TextButton", {
			Name = name,
			BackgroundColor3 = hex(tokens[fill]),
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			TextColor3 = hex(Theme.textOn(tokens, fill)),
			Text = text,
		}, parent)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, b)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b)
		return b
	end
	local chip = button("DefenceQuit", d.text.button, "paper", d.layer)
	chip.Visible = false
	d.Fit.apply(chip, d.slots.button)
	local ask = new("Frame", {
		Name = "DefenceQuitAsk",
		Visible = false,
		BackgroundColor3 = hex(tokens.paper),
	}, d.layer)
	d.Fit.apply(ask, d.slots.confirm)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.card) }, ask)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, ask)
	new("TextLabel", {
		Name = "Ask",
		Size = UDim2.fromScale(0.92, 0.36),
		Position = UDim2.fromScale(0.04, 0.06), -- device-check: ignore (the line inside the card)
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextSize = Theme.size("heading", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		Text = d.text.ask,
	}, ask)
	local stay = button("Stay", d.text.no, "kraft", ask)
	stay.Size, stay.Position = UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.05, 0.5) -- device-check: ignore (a button inside the card)
	local yes = button("Quit", d.text.yes, "accent", ask)
	yes.Size, yes.Position = UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.53, 0.5) -- device-check: ignore (a button inside the card)

	local api = {}
	function api.render(on: boolean)
		chip.Visible = on and not ask.Visible
		if not on then
			ask.Visible = false
		end
	end
	d.tap(chip, function()
		ask.Visible, chip.Visible = true, false
	end)
	d.tap(stay, function()
		ask.Visible, chip.Visible = false, true
	end)
	d.tap(yes, function()
		ask.Visible, chip.Visible = false, false
		d.quit()
	end)
	return api
end

return DefenceQuit
