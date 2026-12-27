--!strict
-- SettingsControls (#1567, beta epic #1562): the Settings card's non-slider rows.
-- `action` is a paper button for one-shot commands like Reset camera — it fires a
-- callback, nothing is saved.
--
--   SettingsControls.action(env, { parent = list, order = 3, key = "resetCamera",
--     label = "Reset camera", onPress = snap })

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
