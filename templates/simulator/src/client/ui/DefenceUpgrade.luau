--!strict
-- Critter Defence upgrade sheet (#1812 D3): the bottom sheet on a tapped tower — species ·
-- Lv N, a tap-to-cycle targeting chip, real dps/range now → next, the upgrade button with
-- its in-run Breeze cost. render(nil) slides it away through env.motion; taps report through
-- deps, the D2 server owns every change.
--   sheet.render(state) -- { towerId, level, bonus, fork?, mode, spent, breeze, warden }
local DefenceUpgrade = {}

DefenceUpgrade.TEXT = table.freeze({
	lvl = "%s · Lv %d",
	nums = "DPS %s → %s · Range %s → %s",
	upgrade = "Upgrade · %s",
	need = "Need %s more",
})

-- The same level scaling Defence.towerDps applies, run on a (maybe forked) species table.
local function dpsOf(tbl: any, level: number, bonus: number): number
	return tbl.dps * (1 + 0.1 * math.max(level - 1, 0)) * (1 + bonus)
end
local function num(v: number): string
	return if v == math.floor(v) then tostring(math.floor(v)) else string.format("%.1f", v)
end

function DefenceUpgrade.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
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
	local name = label({ Name = "Name", Position = s(0.06, 0.05), Size = s(0.6, 0.1) }, card, 20)
	local nums = label({ Name = "Nums", Position = s(0.06, 0.28), Size = s(0.88, 0.08) }, card, 16)
	local upgrade = button({
		Name = "Upgrade",
		Position = s(0.06, 0.42),
		Size = s(0.88, 0.16),
		BackgroundColor3 = hex(tokens.buy),
		TextColor3 = hex(tokens.chalk),
	}, card)

	local api, st = { root = root }, nil :: any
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
		local spec = Forks.tower(Defence.TOWERS[state.towerId] or {}, state.towerId, state.fork)
		local lvl, bonus = state.level or 1, state.bonus or 0
		name.Text = fmt(T.lvl, (d.name and d.name(state.towerId)) or state.towerId, lvl)
		nums.Text = fmt(
			T.nums,
			num(dpsOf(spec, lvl, bonus)),
			num(dpsOf(spec, lvl + 1, bonus)),
			num(spec.range or 0),
			num(spec.range or 0)
		)
		local cost = Defence.upgradeCost(state.towerId, lvl)
		local short = (state.breeze or 0) < cost
		upgrade.Text = if short
			then fmt(T.need, num(cost - (state.breeze or 0)))
			else fmt(T.upgrade, num(cost))
		upgrade.BackgroundColor3 = hex(if short then "#8c9aa8" else tokens.buy) -- the house grey for a disabled action
	end
	return api
end

return DefenceUpgrade
