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

-- A placed tower's stand is named `DefenceTower_<uid>` (DefenceServer); the tap raycast
-- maps a hit part back to the inventory uid the sync tower rows key by.
function DefenceUpgrade.uidOf(name: string): string?
	return string.match(name, "^DefenceTower_(.+)$") :: string?
end

-- The sheet's render state for one DefenceSync tower row: the row's fields plus the
-- client's own breeze/warden and the critter's bonus (item.power or the species').
function DefenceUpgrade.stateOf(tower: any, breeze: number, bonus: number, warden: number): any
	return {
		towerId = tower.towerId,
		level = tower.level,
		bonus = bonus,
		fork = tower.fork,
		mode = tower.mode,
		spent = tower.spent,
		breeze = breeze,
		warden = warden,
	}
end

function DefenceUpgrade.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local UDim, E, AutoY = rbx.UDim.new, rbx.Enum, rbx.Enum.AutomaticSize.Y
	local kraftText = hex(Theme.textOn(tokens, "kraft")) -- text on the violet sheet/peek fills
	local Defence, Forks, fmt = d.defence, d.forks, string.format
	local T, s = DefenceUpgrade.TEXT, UDim2.fromScale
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
		new("UICorner", { CornerRadius = UDim(0, Theme.radius.small) }, b)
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
	-- The card hugs its rows: AutomaticSize Y over a list layout, bottom-anchored; the drop tracks it.
	local wrap = new("Frame", { Name = "Wrap", Size = UDim2.new(1, 0, 0, 0) }, root)
	wrap.AnchorPoint, wrap.Position = Vector2.new(0, 1), s(0, 1)
	wrap.AutomaticSize, wrap.BackgroundTransparency = AutoY, 1
	local drop = new("Frame", { Name = "Drop", Size = s(1, 1) }, wrap)
	drop.Position = UDim2.fromOffset(0, 4) -- device-check: ignore (the sheet's drop)
	drop.BackgroundColor3, drop.Active = hex(tokens.ink), true
	new("UICorner", { CornerRadius = UDim(0, Theme.radius.large) }, drop)
	local card = new("Frame", { Name = "Card", Size = UDim2.new(1, 0, 0, 0) }, wrap)
	card.AutomaticSize, card.BackgroundColor3, card.Active = AutoY, hex(tokens.paper), true
	new("UICorner", { CornerRadius = UDim(0, Theme.radius.large) }, card)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, card)
	new("UIPadding", {
		PaddingTop = UDim(0, 10),
		PaddingBottom = UDim(0, 10),
		PaddingLeft = UDim(0, 12),
		PaddingRight = UDim(0, 12),
	}, card)
	new("UIListLayout", { Padding = UDim(0, 6), SortOrder = E.SortOrder.LayoutOrder }, card)
	local head =
		new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 1 }, card)
	head.BackgroundTransparency = 1
	local medal = new("Frame", { Name = "Medal", Size = UDim2.new(0.14, 0, 0.9, 0) }, head)
	medal.BackgroundColor3 = hex(tokens.paper)
	new("UICorner", { CornerRadius = UDim(0.5, 0) }, medal)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, medal)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, medal)
	local name = label({ Name = "Name", Position = s(0.17, 0.02), Size = s(0.5, 0.42) }, head, 20)
	local forkTag =
		label({ Name = "Fork", Position = s(0.17, 0.5), Size = s(0.32, 0.46) }, head, 14)
	forkTag.BackgroundTransparency, forkTag.BackgroundColor3, forkTag.Visible =
		0, hex(tokens.kraft), false
	forkTag.TextColor3 = kraftText
	new("UICorner", { CornerRadius = UDim(0.5, 0) }, forkTag)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, forkTag)
	local chip = button({ Name = "Mode", Position = s(0.68, 0.08), Size = s(0.32, 0.84) }, head)
	chip.BackgroundColor3, chip.TextColor3 = hex(tokens.kraft), kraftText
	local nums = label({ Name = "Nums", Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 2 }, card, 16)
	local upgrade =
		button({ Name = "Upgrade", Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 3 }, card)
	upgrade.BackgroundColor3, upgrade.TextColor3 = hex(tokens.buy), hex(tokens.chalk)

	-- Fork pick at FORK_LEVEL: two cards side by side in a row, or one locked card under Warden.
	local forkRow = new("Frame", {
		Name = "ForkRow",
		Size = UDim2.new(1, 0, 0, 120),
		LayoutOrder = 4,
		BackgroundTransparency = 1,
		Visible = false,
	}, card)
	local function forkCard(i: number): any
		local f = button({
			Name = `Fork{i}`,
			Position = s((i - 1) * 0.51, 0),
			Size = s(0.49, 1),
			BackgroundColor3 = hex(tokens.kraft),
			Visible = false,
			Text = "",
		}, forkRow)
		label({
			Name = "Title",
			Position = s(0.06, 0.06),
			Size = s(0.88, 0.2),
			TextColor3 = kraftText,
		}, f, 15)
		label({
			Name = "Nums",
			Position = s(0.06, 0.28),
			Size = s(0.88, 0.18),
			RichText = true,
			TextColor3 = kraftText,
		}, f, 14)
		local blurb = label({
			Name = "Blurb",
			Position = s(0.06, 0.46),
			Size = s(0.88, 0.32),
			TextColor3 = kraftText,
		}, f, 14)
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
		Size = UDim2.new(1, 0, 0, 52),
		LayoutOrder = 4,
		BackgroundColor3 = hex(tokens.ink),
		BackgroundTransparency = 0.35, -- dimmed ink: a locked action
		TextColor3 = hex(tokens.chalk),
		Text = T.forkLock,
		Visible = false,
		Active = false,
	}, card)
	local foot =
		new("Frame", { Name = "Foot", Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 6 }, card)
	foot.BackgroundTransparency = 1
	local sell = button({ Name = "Sell", Size = s(0.38, 1) }, foot)
	sell.BackgroundColor3, sell.TextColor3 = hex(tokens.kraft), kraftText
	local ask = label({ Name = "SellAsk", Position = s(0.4, 0), Size = s(0.42, 1) }, foot, 14)
	ask.Visible, ask.TextXAlignment = false, E.TextXAlignment.Right
	local yes = button({ Name = "SellYes", Position = s(0.84, 0), Size = s(0.16, 1) }, foot)
	yes.BackgroundColor3, yes.TextColor3 = hex(tokens.close), hex(tokens.chalk)
	yes.Text, yes.Visible = T.yes, false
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
		upgrade.Visible, lock.Visible, forkRow.Visible = not open and not blocked, blocked, open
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
