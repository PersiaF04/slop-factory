--!strict
-- Critter Defence upgrade sheet (#1812 D3): the bottom sheet on a tapped tower — medallion,
-- species · Lv N · fork tag, a tap-to-cycle targeting chip, real dps/range now → next, the
-- upgrade button with its in-run Breeze cost, and a sell row that asks once inline.
-- render(nil) slides it away through env.motion; taps report through deps, D2 owns changes.
--   sheet.render(state) -- { towerId, level, bonus, fork?, mode, spent, breeze, warden }
local DefenceUpgrade = {}

DefenceUpgrade.TEXT = table.freeze({
	lvl = "%s · Lv %d",
	nums = "DPS %s → %s · Range %s → %s",
	upgrade = "Upgrade · %s",
	short = "Upgrade · %s\nNeed %s more",
	aim = "Aim: %s",
	modes = { first = "First", strongest = "Strongest", closest = "Closest" },
	sell = "Sell · +%s",
	sellAsk = "Sell for %s?",
	yes = "Yes",
	forkLock = "Forks open at Warden 2",
	forkNums = "dps %s · range %s",
	pick = "Pick",
})

-- The same level scaling Defence.towerDps applies, run on a (maybe forked) species table.
local function dpsOf(tbl: any, level: number, bonus: number): number
	return tbl.dps * (1 + 0.1 * math.max(level - 1, 0)) * (1 + bonus)
end
local function forked(tbl: any, key: string): any -- a fork's field, or its base when absent
	return tbl and tbl[key] or 1
end
local function num(v: number): string
	return if v == math.floor(v) then tostring(math.floor(v)) else string.format("%.1f", v)
end

function DefenceUpgrade.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local Defence, Forks, fmt = d.defence, d.forks, string.format
	local T, s = DefenceUpgrade.TEXT, UDim2.fromScale
	local kraftText = hex(Theme.textOn(tokens, "kraft")) -- text on the violet sheet/peek fills
	local font = Theme.font("label", rbx.Font, rbx.Enum)
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function typ(gui: any, max: number): any -- label font + the 14 px floor
		gui.FontFace, gui.TextScaled, gui.TextColor3 = font, true, gui.TextColor3 or hex(tokens.ink)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = max }, gui)
		return gui
	end
	local function label(props: { [string]: any }, parent: any, max: number): any
		props.BackgroundTransparency = 1
		return typ(new("TextLabel", props, parent), max)
	end
	local function button(props: { [string]: any }, parent: any): any
		local b = typ(new("TextButton", props, parent), 18)
		b.AutoButtonColor = false
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, b)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b) -- the touch floor
		return b
	end
	local root = new(
		"Frame",
		{ Name = "DefenceUpgrade", BackgroundTransparency = 1, Visible = false },
		d.layer
	)
	if d.Fit and d.slot then
		d.Fit.apply(root, d.slot)
	end
	local rest = root.Position
	local card
	for i, tone in { "ink", "paper" } do -- a dark drop under the paper, as every card
		card = new("Frame", {
			Name = if i == 2 then "Card" else "Drop",
			Size = s(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 4 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
			Active = true,
		}, root)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.large) }, card)
		if i == 2 then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, card)
		end
	end
	local medal = new("Frame", {
		Name = "Medal",
		Position = s(0.04, 0.05),
		Size = s(0.15, 0.15),
		BackgroundColor3 = hex(tokens.paper),
	}, card)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, medal)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, medal)
	local name = label({ Name = "Name", Position = s(0.22, 0.05), Size = s(0.44, 0.1) }, card, 20)
	local forkTag = label(
		{ Name = "Fork", Position = s(0.22, 0.14), Size = s(0.3, 0.08), Visible = false },
		card,
		14
	)
	forkTag.BackgroundTransparency, forkTag.BackgroundColor3, forkTag.TextColor3 =
		0, hex(tokens.kraft), kraftText
	new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, forkTag)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, forkTag)
	local chip = button({
		Name = "Mode",
		Position = s(0.7, 0.06),
		Size = s(0.26, 0.11),
		BackgroundColor3 = hex(tokens.kraft),
		TextColor3 = kraftText,
	}, card)
	local nums = label({ Name = "Nums", Position = s(0.06, 0.24), Size = s(0.88, 0.08) }, card, 16)
	local upgrade = button({
		Name = "Upgrade",
		Position = s(0.06, 0.42),
		Size = s(0.88, 0.16),
		BackgroundColor3 = hex(tokens.buy),
		TextColor3 = hex(tokens.chalk),
	}, card)

	-- Fork pick at FORK_LEVEL: two cards side by side, or one locked card under Warden.
	local function forkCard(i: number): any
		local f = button({
			Name = `Fork{i}`,
			Position = s(0.06 + (i - 1) * 0.45, 0.4),
			Size = s(0.43, 0.32),
			BackgroundColor3 = hex(tokens.kraft),
			Visible = false,
			Text = "",
		}, card)
		label(
			{ Name = "Title", Position = s(0.06, 0.06), Size = s(0.88, 0.2), TextColor3 = kraftText },
			f,
			15
		)
		label({
			Name = "Nums",
			Position = s(0.06, 0.28),
			Size = s(0.88, 0.18),
			TextColor3 = kraftText,
			RichText = true,
		}, f, 14)
		local blurb = label(
			{
				Name = "Blurb",
				Position = s(0.06, 0.46),
				Size = s(0.88, 0.32),
				TextColor3 = kraftText,
			},
			f,
			14
		)
		blurb.TextWrapped, blurb.TextYAlignment = true, rbx.Enum.TextYAlignment.Top
		local pick = typ(
			new("TextLabel", {
				Name = "Pick",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = s(0.5, 0.78),
				Size = s(0.6, 0.18),
				BackgroundColor3 = hex(tokens.accent),
				TextColor3 = hex(tokens.chalk),
				Text = T.pick,
			}, f),
			14
		)
		new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, pick)
		return f
	end
	local forks, forkIds = { forkCard(1), forkCard(2) }, {} :: { string }
	local lock = button({
		Name = "ForkLock",
		Position = s(0.06, 0.42),
		Size = s(0.88, 0.16),
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 0.35, -- dimmed ink: a locked action
		TextColor3 = hex(tokens.chalk),
		Text = T.forkLock,
		Visible = false,
		Active = false,
	}, card)
	local sell = button({
		Name = "Sell",
		Position = s(0.06, 0.8),
		Size = s(0.36, 0.13),
		BackgroundColor3 = hex(tokens.kraft),
		TextColor3 = kraftText,
	}, card)
	local ask = label({
		Name = "SellAsk",
		Position = s(0.46, 0.8),
		Size = s(0.3, 0.13),
		Visible = false,
		TextXAlignment = rbx.Enum.TextXAlignment.Right,
	}, card, 14)
	local yes = button({
		Name = "SellYes",
		Position = s(0.8, 0.8),
		Size = s(0.14, 0.13),
		BackgroundColor3 = hex(tokens.close),
		TextColor3 = hex(tokens.chalk),
		Text = T.yes,
		Visible = false,
	}, card)
	local api, st, artOf = { root = root }, nil :: any, nil :: any
	local function mult(v: number): string -- ×N, accent when the fork raises it
		return if v > 1
			then fmt('<font color="%s">×%s</font>', tokens.accent, num(v))
			else "×" .. num(v)
	end
	local function slide(away: boolean)
		local hidden = UDim2.new(rest.X.Scale, rest.X.Offset, 1, 80) -- below the screen edge
		if not d.motion then
			root.Visible, root.Position = not away, rest
			return
		end
		if away then
			local tw = d.motion.tween(root, "sheetClose", { Position = hidden })
			local done = function()
				root.Visible, root.Position = false, rest
			end
			if tw and tw.Completed then
				tw.Completed:Once(done)
			else
				done()
			end
		else
			root.Position, root.Visible = hidden, true
			if not d.motion.tween(root, "sheet", { Position = rest }) then
				root.Position = rest
			end
		end
	end
	if d.tap then
		d.tap(chip, function()
			if st and d.mode then
				d.mode(Forks.nextMode(st.mode or "first"))
			end
		end)
		for i, f in forks do
			d.tap(f, function()
				if st and d.fork and forkIds[i] then
					d.fork(st.towerId, forkIds[i])
				end
			end)
		end
		d.tap(sell, function()
			if st then
				ask.Text, ask.Visible, yes.Visible =
					fmt(T.sellAsk, num(Forks.refund(st.spent or 0))), true, true
			end
		end)
		d.tap(yes, function()
			if st and d.sell then
				d.sell(st.towerId)
			end
		end)
		d.tap(upgrade, function()
			if
				st
				and d.upgrade
				and (st.breeze or 0) >= Defence.upgradeCost(st.towerId, st.level or 1)
			then
				d.upgrade(st.towerId)
			end
		end)
	end

	function api.render(state: any)
		if state == nil then
			st = nil
			slide(true)
			return
		end
		if not root.Visible then
			slide(false)
		end
		st = state
		ask.Visible, yes.Visible = false, false
		local spec = Forks.tower(Defence.TOWERS[state.towerId] or {}, state.towerId, state.fork)
		local lvl, bonus = state.level or 1, state.bonus or 0
		name.Text = fmt(T.lvl, (d.name and d.name(state.towerId)) or state.towerId, lvl)
		local word = state.fork and Forks.TEXT[state.fork]
		forkTag.Text, forkTag.Visible = word and word[1] or "", word ~= nil
		chip.Text = fmt(T.aim, T.modes[state.mode] or state.mode or T.modes.first)
		nums.Text = fmt(
			T.nums,
			num(dpsOf(spec, lvl, bonus)),
			num(dpsOf(spec, lvl + 1, bonus)),
			num(spec.range or 0),
			num(spec.range or 0)
		)
		-- The action area: fork cards at FORK_LEVEL, a locked card under Warden, else upgrade.
		local open = Forks.open(lvl, state.fork, state.warden or 0)
		local blocked = lvl >= Forks.FORK_LEVEL and not state.fork and not open
		local cost = Defence.upgradeCost(state.towerId, lvl)
		local short = (state.breeze or 0) < cost
		upgrade.Text = if short
			then fmt(T.short, num(cost), num(cost - (state.breeze or 0)))
			else fmt(T.upgrade, num(cost))
		upgrade.BackgroundColor3 = hex(if short then tokens.ink else tokens.buy)
		upgrade.BackgroundTransparency = if short then 0.35 else 0 -- dimmed ink for a disabled action
		upgrade.TextColor3 = hex(if short then tokens.ink else tokens.chalk) -- ink reads on the grey
		upgrade.Visible, lock.Visible = not open and not blocked, blocked
		if open then
			local ids = {}
			for id in Forks.FORKS[state.towerId] or {} do
				ids[#ids + 1] = id
			end
			table.sort(ids)
			for i = 1, 2 do
				local f, id = forks[i], ids[i]
				forkIds[i], f.Visible = id, id ~= nil
				if id then
					local txt = Forks.TEXT[id] or { id, "" }
					f:FindFirstChild("Title").Text = txt[1]
					f.Blurb.Text = txt[2]
					f.Nums.Text = fmt(
						T.forkNums,
						mult(forked(Forks.FORKS[state.towerId][id], "dps")),
						mult(forked(Forks.FORKS[state.towerId][id], "range"))
					)
				end
			end
		else
			forks[1].Visible, forks[2].Visible = false, false
		end
		sell.Text = fmt(T.sell, num(Forks.refund(state.spent or 0)))
		if d.icon and artOf ~= state.towerId then
			artOf = state.towerId
			local art = d.icon(state.towerId)
			art.Name, art.Parent, art.Size = "Art", medal, s(1, 1)
		end
	end
	return api
end

return DefenceUpgrade
