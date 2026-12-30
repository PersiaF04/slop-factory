--!strict
-- TradePanel (#1756): the trade board inside the pets card — "Mine" and "Theirs" columns
-- of the offered critters (a header tick marks that side's server confirm), a Ready ->
-- Confirm lock behind a 3 s countdown, and the scam-safe diff: rows an offer gained,
-- dropped or swapped since the last TradeSync light premium, and any change after Ready
-- re-arms the lock. The server clears both confirms on any offer change (framework's
-- Trades.offer), so the re-arm rides the same sync the highlight does.
--   board.render(view) -- { mine = {uid}, theirs = {name}, confirmed = {mine, theirs} }

local TradePanel = {}

TradePanel.LOCK = 3 -- seconds the Ready tap's countdown runs before Confirm unlocks

TradePanel.TEXT = table.freeze({
	mine = "Mine",
	theirs = "Theirs",
	tick = " ✓",
	ready = "Ready",
	counting = "Ready in %d",
	confirm = "Confirm trade",
	locked = "Locked in ✓",
	cancel = "Cancel",
	empty = "—",
})

-- deps: rbx, theme (shared/Theme), parent, phone, size (Rules.TRADE.size),
-- delay (task.delay), nameOf(uid) -> pet name, confirm(), cancel().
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
	local confirmBtn, confirmText
	local state, gen, prev = "idle", 0, nil :: any
	local words = { idle = TEXT.ready, armed = TEXT.confirm, locked = TEXT.locked }
	local fills = { idle = "skyDeep", armed = "accent", locked = "buy" }
	local function paint()
		if words[state] then -- "arming" keeps the tick's countdown text
			confirmText.Text = words[state]
		end
		confirmBtn.BackgroundColor3 = hex(fills[state] or "accent")
	end
	local function tap() -- Ready arms the countdown; a tap during it does nothing
		if state == "armed" then
			d.confirm() -- the server answers confirmed[1]; the next render locks
			return
		end
		if state ~= "idle" then
			return
		end
		state, gen = "arming", gen + 1
		local g = gen
		confirmText.Text = string.format(TEXT.counting, TradePanel.LOCK)
		paint()
		for i = 1, TradePanel.LOCK do
			d.delay(i, function()
				if g ~= gen then
					return -- re-armed by an offer change, or the trade closed
				end
				if i < TradePanel.LOCK then
					confirmText.Text = string.format(TEXT.counting, TradePanel.LOCK - i)
				else
					state = "armed"
					paint()
				end
			end)
		end
	end
	confirmBtn, confirmText = action("Confirm", "skyDeep", 1, tap)
	local _, cancelText = action("Cancel", "close", 2, d.cancel)
	cancelText.Text = TEXT.cancel

	local api: any = { root = root }
	function api.render(view: any)
		if not view then
			root.Visible, state, prev = false, "idle", nil
			gen += 1 -- a pending countdown dies with the trade
			return
		end
		root.Visible = true
		local names = { {}, view.theirs }
		for i, uid in view.mine do
			names[1][i] = d.nameOf(uid)
		end
		local anyChange = false
		for side = 1, 2 do
			local col, now = cols[side], if side == 1 then view.mine else view.theirs
			local before = prev and (if side == 1 then prev.mine else prev.theirs)
			col.head.Text = col.title .. (if view.confirmed[side] then TEXT.tick else "")
			for i, row in col.rows do
				local changed = before ~= nil and before[i] ~= now[i] -- gained, dropped or swapped
				anyChange = anyChange or changed
				row.Text = names[side][i] or TEXT.empty
				row.BackgroundTransparency = if changed then 0 else 1
				if changed then
					row.BackgroundColor3 = hex("premium") -- the changed row lights
				end
			end
		end
		if anyChange and state ~= "idle" then -- a post-ready change re-arms the lock
			state, gen = "idle", gen + 1
		end
		if view.confirmed[1] then
			state = "locked"
		elseif state == "locked" then
			state = "idle" -- the server cleared my confirm; the diff already lit the row
		end
		paint()
		prev = { mine = view.mine, theirs = view.theirs }
	end
	return api
end

return TradePanel
