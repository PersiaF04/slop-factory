--!strict
-- ResultCard (#1756 lane U2, #1760): plays a MinigameSession.Result on the mgResult slot —
-- stars pop one at a time (~80 ms hit-stop each), the score counts up, a NEW BEST stamp lands
-- when newBest, rewards fly to the HUD via CoinFly, a level + xp line, an optional friends
-- rank, and Again / Leave fire MinigameAgain / MinigameLeave through deps. Gated motion
-- settles every beat at once. Built once, replayed per result; lane M1 mounts and wires it.
--
--   local card = ResultCard.mount({ rbx, theme, Fit, slot, layer, motion, delay, tap,
--     coinFly, panel, fmt, text, phone })
--   card.play(result, { again = send, leave = send })
local ResultCard = {}

local COUNT_STEPS, STAR_GAP, FLY_AT = 12, 0.08, 0.9 -- count-up frames, star stagger, fly beat

function ResultCard.mount(d: any)
	local rbx, Theme, motion, text = d.rbx, d.theme, d.motion, d.text
	local t = Theme.base
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2 -- device-check: ignore (inner layout inside the slot-placed card)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	-- A TextLabel on `role` (never TextScaled, >=14 on a phone).
	local function label(parent: any, order: number, props: { [string]: any }, role: string?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextColor3 = 1, hex("ink")
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		l.LayoutOrder = order
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end
	-- A labelled tappable chip (accent for the main action, paper for the quiet one).
	local function chip(parent: any, order: number, fill: string): any
		local c = new("TextButton", {
			BackgroundColor3 = hex(fill),
			BorderSizePixel = 0,
			TextColor3 = hex("ink"),
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
			LayoutOrder = order,
			Size = UDim2.fromScale(0.42, 1),
		}, parent)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, c)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, c)
		new("UITextSizeConstraint", { MinTextSize = 14 }, c)
		return c
	end
	-- A transparent row at `h` height, children centred side by side.
	local function row(parent: any, order: number, h: number): any
		local f = new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, h),
			LayoutOrder = order,
		}, parent)
		new("UIListLayout", {
			FillDirection = rbx.Enum.FillDirection.Horizontal,
			HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
			VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, 8),
		}, f)
		return f
	end

	local card, body, close = d.panel(text.title)
	card.Name, card.Visible = "ResultCard", false
	d.Fit.apply(card, d.slot)
	card.Parent = d.layer
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		Padding = rbx.UDim.new(0, 4),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, body)
	local outcome = label(body, 1, { Name = "Outcome", Size = UDim2.fromScale(1, 0.12) }, "heading")
	local starRow = row(body, 2, 0.14)
	starRow.Name = "Stars"
	local stars = {}
	for i = 1, 3 do
		stars[i] =
			label(starRow, i, { Name = `Star{i}`, Text = "★", TextTransparency = 0.7 }, "heading")
	end
	local score = label(body, 3, { Name = "Score", Size = UDim2.fromScale(1, 0.14) }, "number")
	local stamp = label(body, 4, {
		Name = "NewBest",
		BackgroundColor3 = hex("premium"),
		BackgroundTransparency = 0,
		Text = text.newBest,
		Rotation = -8,
		Visible = false,
		Size = UDim2.fromScale(0.4, 0.09),
	})
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, stamp)
	local rewards = row(body, 5, 0.12)
	rewards.Name = "Rewards"
	local chips = {}
	for i = 1, 3 do
		chips[i] = label(rewards, i, { Name = `Reward{i}`, Visible = false })
	end
	local xp = label(body, 6, { Name = "Xp", Size = UDim2.fromScale(1, 0.08) })
	local rank = label(body, 7, { Name = "Rank", Visible = false, Size = UDim2.fromScale(1, 0.08) })
	local buttons = row(body, 8, 0.18)
	buttons.Name = "Buttons"
	local again = chip(buttons, 1, "accent")
	again.Name = "Again"
	again.Text = text.again
	local leave = chip(buttons, 2, "paper")
	leave.Name = "Leave"
	leave.Text = text.leave
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, leave)

	local send: any = { again = function() end, leave = function() end }
	local function fold()
		motion.close(card, function()
			card.Visible = false
		end)
	end
	for _, pair in { { again, "again" }, { leave, "leave" }, { close, "leave" } } do
		d.tap(pair[1], function()
			send[pair[2]]()
			fold()
		end)
	end

	local api: any = { root = card }
	function api.play(result: any, intent: any)
		send.again, send.leave = intent.again, intent.leave
		outcome.Text = text[result.outcome] or text.done
		stamp.Visible = result.newBest == true
		score.Text = d.fmt(0)
		xp.Text = string.format(text.xp, result.level or 1, d.fmt(result.xp or 0))
		rank.Visible = result.rank ~= nil
		if result.rank then
			rank.Text = string.format(text.rank, result.rank)
		end
		for i, c in chips do
			local r = (result.rewards or {})[i]
			c.Visible = r ~= nil
			if r then
				c.Text =
					string.format(text.reward, d.fmt(r.amount or 1), r.currency or r.item or "")
			end
		end
		card.Visible = true
		motion.open(card)
		for i = 1, 3 do
			local lit = i <= (result.stars or 0)
			local function pop()
				stars[i].TextTransparency = lit and 0 or 0.7
				if lit then
					motion.scale(stars[i], "pulse")
				end
			end
			if lit and motion.enabled() then
				d.delay(STAR_GAP * i, pop)
			else
				pop()
			end
		end
		local target, i = result.score or 0, 0
		local function tick()
			i += 1
			score.Text = d.fmt(math.floor(target * i / COUNT_STEPS + 0.5))
			if i < COUNT_STEPS then
				d.delay(0.045, tick)
			end
		end
		local function fly()
			for _, r in result.rewards or {} do
				if d.coinFly and r.currency and (r.amount or 0) > 0 then
					d.coinFly.gain(r.currency, r.amount)
				end
			end
		end
		if motion.enabled() then
			tick()
			d.delay(FLY_AT, fly)
		else
			score.Text = d.fmt(target)
			fly()
		end
	end
	return api
end

return ResultCard
