--!strict
-- SettingsControls (#1567, beta epic #1562): the Settings card's non-slider rows.
-- `toggle` is a full-width Selectable row with an on/off paper pill — a tap sends the
-- intent, the pill only changes when `apply` echoes the synced setting back, so the UI
-- never lies about what the server saved. `action` is a paper button for one-shot
-- commands like Reset camera.
--
--   local t = SettingsControls.toggle(env, { parent = list, order = 3, key = "hideKites",
--     label = "Hide other kites", send = send })
--   t.show(settings.hideKites)

local SettingsControls = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum/Font
	theme: any, -- ReplicatedStorage.Simulator.Theme
	phone: boolean?,
	on: ((node: any, event: string, fn: any) -> ())?,
}

export type Opts = {
	parent: any,
	order: number,
	key: string,
	label: string,
}

local function connect(env: Env, node: any, event: string, fn: any)
	(env.on or function(n: any, e: string, f: any)
		n[e]:Connect(f)
	end)(node, event, fn)
end

local function inst(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local o = rbx.Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function labelInst(env: Env, parent: any, text: string, order: number?): any
	local rbx, Theme = env.rbx, env.theme
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	return inst(rbx, "TextLabel", {
		Name = "Label",
		Size = UDim2.new(0.7, 0, 1, 0),
		BackgroundTransparency = 1,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", env.phone),
		TextColor3 = rbx.Color3.fromHex(Theme.base.ink),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = order,
	}, parent)
end

function SettingsControls.toggle(
	env: Env,
	opts: Opts & {
		send: (key: string, value: boolean) -> (),
		words: { on: string, off: string },
	}
): any
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)

	local row = inst(rbx, "TextButton", {
		Name = `Row{opts.key}`,
		Text = "",
		Selectable = true,
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = opts.order,
	}, opts.parent)
	labelInst(env, row, opts.label)
	local pill = inst(rbx, "TextLabel", {
		Name = "Pill",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.26, 0, 0.72, 0),
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", env.phone),
	}, row)
	inst(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, pill)
	inst(rbx, "UIStroke", {
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.hairline,
	}, pill)

	local state = false
	local function show(on: boolean)
		state = on
		pill.Text = if on then opts.words.on else opts.words.off
		pill.BackgroundColor3 = rbx.Color3.fromHex(if on then tokens.buy else tokens.close)
		pill.TextColor3 = rbx.Color3.fromHex(tokens.chalk)
	end
	show(false)
	connect(env, row, "Activated", function()
		opts.send(opts.key, not state)
	end)

	return table.freeze({ row = row, show = show })
end

function SettingsControls.action(env: Env, opts: Opts & { onPress: () -> () }): any
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local button = inst(rbx, "TextButton", {
		Name = `Row{opts.key}`,
		Selectable = true,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.kraft),
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", env.phone),
		TextColor3 = rbx.Color3.fromHex(tokens.chalk),
		Text = opts.label,
		LayoutOrder = opts.order,
	}, opts.parent)
	inst(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, button)
	inst(rbx, "UIStroke", {
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.hairline,
	}, button)
	connect(env, button, "Activated", opts.onPress)
	return button
end

return table.freeze(SettingsControls)
