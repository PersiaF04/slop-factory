--!strict
-- TradePanel (#1756, slice 1): the trade board inside the pets card — "Mine" and "Theirs"
-- columns of the offered critters (a header tick marks that side's server confirm),
-- Confirm and Cancel under them, and the scam-safe diff: rows an offer gained, dropped or
-- swapped since the last TradeSync light premium. Slice 2 adds the Ready -> Confirm lock
-- behind a 3 s countdown and the post-ready re-arm.
--   board.render(view) -- { mine = {uid}, theirs = {name}, confirmed = {mine, theirs} }

local TradePanel = {}

TradePanel.TEXT = table.freeze({
	mine = "Mine",
	theirs = "Theirs",
	tick = " ✓",
	confirm = "Confirm trade",
	locked = "Locked in ✓",
	cancel = "Cancel",
	empty = "—",
})

-- deps: rbx, theme (shared/Theme), parent, phone, size (Rules.TRADE.size),
-- nameOf(uid) -> pet name, confirm(), cancel().
function TradePanel.mount(d: any)
	local rbx, T, TEXT = d.rbx, d.theme, TradePanel.TEXT
	local tokens, UDim2 = T.base, rbx.UDim2
	local function hex(k: string): any
		return rbx.Color3.fromHex(tokens[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(parent: any, props: { [string]: any }, chalk: boolean?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency, l.TextStrokeTransparency = 1, 1
		l.TextColor3 = hex(if chalk then "chalk" else "ink")
		l.FontFace, l.TextSize = T.font("label", rbx.Font, rbx.Enum), T.size("label", d.phone)
		return l
	end
	local function listed(name: string, parent: any, fill: string?): any
		local f = new("Frame", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = rbx.Enum.AutomaticSize.Y,
			BackgroundColor3 = hex(fill or "paper"),
			BackgroundTransparency = if fill then 0 else 1,
		}, parent)
		new("UIListLayout", { SortOrder = rbx.Enum.SortOrder.LayoutOrder }, f)
		return f
	end
	local root = listed("TradePanel", d.parent)
	root.Visible = false
	local columns = listed("Columns", root)
	local across = columns:FindFirstChildOfClass("UIListLayout")
	across.FillDirection, across.Padding = rbx.Enum.FillDirection.Horizontal, rbx.UDim.new(0, 8)
	local function column(name: string, title: string): any
		local col = listed(name, columns, "paper")
		col.Size = UDim2.new(0.5, -4, 0, 0)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, T.radius.small) }, col)
		new("UIStroke", { Color = hex("ink"), Thickness = T.stroke.hairline }, col)
		local head = label(col, { Name = "Head", Size = UDim2.new(1, 0, 0, 22) })
		local rows = {}
		for i = 1, d.size do
			rows[i] = label(col, { Name = `Row{i}`, Size = UDim2.new(1, 0, 0, 24) })
		end
		return { head = head, rows = rows, title = title }
	end
	local cols = { column("Mine", TEXT.mine), column("Theirs", TEXT.theirs) }
	local function action(name: string, fill: string, order: number, onTap: () -> ()): (any, any)
		local b = new("TextButton", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundColor3 = hex(fill),
			LayoutOrder = order,
			Text = "",
		}, root)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, T.radius.small) }, b)
		b.Activated:Connect(onTap)
		return b, label(b, { Name = "Text", Size = UDim2.fromScale(1, 1) }, true)
	end
	local confirmBtn, confirmText = action("Confirm", "accent", 1, d.confirm)
	local _, cancelText = action("Cancel", "close", 2, d.cancel)
	cancelText.Text = TEXT.cancel

	local api: any = { root = root }
	local prev: any = nil
	function api.render(view: any)
		if not view then
			root.Visible, prev = false, nil
			return
		end
		root.Visible = true
		local names = { {}, view.theirs }
		for i, uid in view.mine do
			names[1][i] = d.nameOf(uid)
		end
		confirmText.Text = if view.confirmed[1] then TEXT.locked else TEXT.confirm
		confirmBtn.BackgroundColor3 = hex(if view.confirmed[1] then "buy" else "accent")
		for side = 1, 2 do
			local col, now = cols[side], if side == 1 then view.mine else view.theirs
			local before = prev and (if side == 1 then prev.mine else prev.theirs)
			col.head.Text = col.title .. (if view.confirmed[side] then TEXT.tick else "")
			for i, row in col.rows do
				local changed = before ~= nil and before[i] ~= now[i] -- gained, dropped or swapped
				row.Text = names[side][i] or TEXT.empty
				row.BackgroundTransparency = if changed then 0 else 1
				if changed then
					row.BackgroundColor3 = hex("premium") -- the changed row lights
				end
			end
		end
		prev = { mine = view.mine, theirs = view.theirs }
	end
	return api
end

return TradePanel
