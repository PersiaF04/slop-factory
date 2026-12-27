--!strict
-- SettingsSlider (#1567, beta epic #1562): one Settings volume row — label on the left, a
-- tap-and-drag rail with a fill and knob, and -/+ step buttons so a gamepad (and anyone
-- who can't aim a drag) still lands every value. `send(key, 0..100)` fires once per
-- release or step, never per pixel — the server rate-limits intents. `show(v)` mirrors
-- the synced setting without sending.
--
--   local s = SettingsSlider.new(env, { parent = list, order = 1, key = "music",
--     label = "Music", send = send })
--   s.show(settings.music)

local SettingsSlider = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum/Font
	theme: any, -- ReplicatedStorage.Simulator.Theme
	phone: boolean?,
	uis: any?, -- UserInputService; drag tracking needs it, so specs may omit it
	on: ((node: any, event: string, fn: any) -> ())?,
}

export type Opts = {
	parent: any,
	order: number,
	key: string,
	label: string,
	send: (key: string, value: number) -> (),
}

function SettingsSlider.new(env: Env, opts: Opts): any
	local rbx, Theme = env.rbx, env.theme
	local tokens = Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local connect = env.on
		or function(node: any, event: string, fn: any)
			node[event]:Connect(fn)
		end

	local row = inst("Frame", {
		Name = `Row{opts.key}`,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = opts.order,
	}, opts.parent)
	inst("TextLabel", {
		Name = "Label",
		Size = UDim2.new(0.3, 0, 1, 0),
		BackgroundTransparency = 1,
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", env.phone),
		TextColor3 = rbx.Color3.fromHex(tokens.ink),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		Text = opts.label,
	}, row)

	local rail = inst("TextButton", {
		Name = "Rail",
		Text = "",
		Selectable = true,
		AutoButtonColor = false,
		AnchorPoint = rbx.Vector2.new(0, 0.5),
		Position = UDim2.new(0.3, 6, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.52, -12, 0.4, 0),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.kraft),
		BackgroundTransparency = 0.4,
	}, row)
	inst("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, rail)
	local fill = inst("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rbx.Color3.fromHex(tokens.buy),
		BorderSizePixel = 0,
	}, rail)
	inst("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, fill)
	local knob = inst("Frame", {
		Name = "Knob",
		Size = UDim2.fromScale(1.15, 1.15),
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY,
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0.5), -- device-check: ignore (knob rides the rail)
		BackgroundColor3 = rbx.Color3.fromHex(tokens.chalk),
	}, rail)
	inst("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, knob)
	inst("UIStroke", {
		Color = rbx.Color3.fromHex(tokens.ink),
		Thickness = Theme.stroke.regular,
	}, knob)

	local value = 0
	local function show(v: number)
		value = math.clamp(math.floor(v + 0.5), 0, 100)
		fill.Size = UDim2.fromScale(math.max(value, 1) / 100, 1)
		knob.Position = UDim2.fromScale(value / 100, 0.5) -- device-check: ignore (knob rides the rail)
	end
	local function at(x: number): number -- a pointer x -> 0..100 along the rail
		local p, s = rail.AbsolutePosition.X, rail.AbsoluteSize.X
		return s > 0 and math.clamp((x - p) / s, 0, 1) * 100 or value
	end

	local dragging = false
	local function held(input: any): boolean
		return input.UserInputType == rbx.Enum.UserInputType.MouseButton1 -- device-check: ignore (pad nudges with the -/+ buttons)
			or input.UserInputType == rbx.Enum.UserInputType.Touch
	end
	connect(rail, "InputBegan", function(input: any)
		if held(input) then
			dragging = true
			show(at(input.Position.X))
		end
	end)
	connect(rail, "InputEnded", function(input: any)
		if dragging and held(input) then
			dragging = false
			opts.send(opts.key, value) -- one intent per drag, not per pixel
		end
	end)
	if env.uis then -- keep tracking a finger that slides off the rail
		connect(env.uis, "InputChanged", function(input: any)
			if dragging then
				show(at(input.Position.X))
			end
		end)
	end
	local steps: { { name: string, mark: string, delta: number, left: boolean } } = {
		{ name = "Down", mark = "-", delta = -10, left = true },
		{ name = "Up", mark = "+", delta = 10, left = false },
	}
	for _, step in steps do
		local button = inst("TextButton", {
			Name = step.name,
			Text = step.mark,
			Selectable = true,
			AnchorPoint = rbx.Vector2.new(if step.left then 0 else 1, 0.5),
			Position = if step.left
				then UDim2.new(0.84, 0, 0.5, 0) -- device-check: ignore (in a slot-placed card)
				else UDim2.new(1, 0, 0.5, 0), -- device-check: ignore (in a slot-placed card)
			Size = UDim2.new(0.08, 0, 0.9, 0),
			BackgroundColor3 = rbx.Color3.fromHex(tokens.paper),
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", env.phone),
			TextColor3 = rbx.Color3.fromHex(tokens.ink),
		}, row)
		connect(button, "Activated", function()
			show(value + step.delta)
			opts.send(opts.key, value)
		end)
	end

	return table.freeze({ row = row, show = show })
end

return table.freeze(SettingsSlider)
