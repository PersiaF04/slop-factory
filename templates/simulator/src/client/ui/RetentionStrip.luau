--!strict
-- Retention strip (#1564): four always-visible HUD chips (playtime gift, daily spin, daily streak,
-- quests) showing countdowns or ready badges; tapping any chip opens its panel.
local RetentionStrip = {}

local function make(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local inst = rbx.Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

function RetentionStrip.mount(env: any, opts: any, frame: any)
	local rbx, L, tokens = env.rbx, opts.logic, opts.theme.base
	local UDim2, Enum, Vector2 = rbx.UDim2, rbx.Enum, rbx.Vector2
	local labelFont = opts.theme.font("label", rbx.Font, Enum)
	local labelSize = opts.theme.size("label", opts.phone)
	frame.BackgroundTransparency = 1
	make(rbx, "UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = rbx.UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, frame)
	local chips: { [string]: any } = {}
	local function chip(id: string, order: number, panel: string): any
		local btn = make(rbx, "TextButton", {
			Name = `Goal_{id}`,
			Size = UDim2.new(0.25, -4, 1, 0),
			AutoButtonColor = false,
			BorderSizePixel = 0,
			FontFace = labelFont,
			TextSize = labelSize,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = order,
		}, frame)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, btn)
		local rim = make(
			rbx,
			"UIStroke",
			{ Thickness = 1.5, Color = rbx.Color3.fromHex(tokens.kraft) },
			btn
		)
		make(rbx, "UITextSizeConstraint", { MinTextSize = 14 }, btn)
		make(rbx, "UISizeConstraint", { MinSize = Vector2.new(44, 44) }, btn)
		opts.tap(btn, function()
			opts.open(panel)
		end)
		if env.motion and env.motion.press then
			env.motion.press(btn)
		end
		return { btn = btn, rim = rim, ready = false }
	end
	return function(state: any, now: number)
		for i, item in L.summary(opts.config, state, now) do
			local c = chips[item.id] or chip(item.id, i, item.panel)
			chips[item.id] = c
			c.btn.Text = item.text
			c.btn.BackgroundColor3 =
				rbx.Color3.fromHex(if item.ready then tokens.buy else tokens.paper)
			c.btn.TextColor3 = rbx.Color3.fromHex(if item.ready then tokens.paper else tokens.ink)
			c.rim.Color = rbx.Color3.fromHex(if item.ready then tokens.premium else tokens.kraft)
			if item.ready and not c.ready and env.motion and env.motion.scale then
				env.motion.scale(c.btn, "pulse")
			end
			c.ready = item.ready
		end
	end
end

return RetentionStrip
