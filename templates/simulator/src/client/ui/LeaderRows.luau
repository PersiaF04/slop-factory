--!strict
-- The leaderboards card's rows (#1210): a pool of paper strips, built once and reused for
-- every board and tab, each a rank disc (gold, silver or bronze for the top three, ink
-- ringed), the name (truncated) and the score; your own row is sky paper with an accent edge.
-- Fresh rows pop in one after another through env.motion, so reduced motion snaps them. Laid
-- out by UIListLayouts only (no positions), coloured and typed by Theme tokens.
--
--   local rows = LeaderRows.new(env, { theme = Theme, phone = small, count = 11 })
--   rows.list.Parent = card
--   rows.draw(HubBoards.rows(...), HubBoards.rankText, true, task.delay)
local LeaderRows = {}

LeaderRows.ROW = 44 -- px a row stands: the touch floor
LeaderRows.STAGGER = 0.025 -- s between rows popping in
LeaderRows.MEDAL = table.freeze({ gold = "premium", silver = "chalk", bronze = "kraft" })

-- Builders the card shares: make(class, props, parent), text(class, role, parent, props)
-- in Theme type (never under 14 px) and hex(role) for a Theme colour.
function LeaderRows.kit(env: any, tk: any, phone: boolean?): any
	local r = env.rbx
	local kit = {}
	function kit.hex(role: string): any
		return r.Color3.fromHex(tk.base[role])
	end
	function kit.make(class: string, props: { [string]: any }, parent: any): any
		local node = r.Instance.new(class)
		for k, v in props do
			node[k] = v
		end
		node.Parent = parent
		return node
	end
	function kit.text(class: string, role: string, parent: any, props: { [string]: any }): any
		props.BackgroundTransparency = props.BackgroundTransparency or 1
		props.FontFace, props.TextSize = tk.font(role, r.Font, r.Enum), tk.size(role, phone)
		props.TextColor3 = props.TextColor3 or kit.hex("ink")
		local node = kit.make(class, props, parent)
		kit.make("UITextSizeConstraint", { MinTextSize = 14 }, node)
		return node
	end
	return kit
end

function LeaderRows.new(env: any, o: { theme: any, phone: boolean?, count: number })
	local r, tk = env.rbx, o.theme
	local kit = LeaderRows.kit(env, tk, o.phone)
	local make, text, hex, UDim2 = kit.make, kit.text, kit.hex, r.UDim2
	local list = make("Frame", { Name = "Rows", Size = UDim2.fromScale(1, 0) }, nil)
	list.AutomaticSize, list.BackgroundTransparency = r.Enum.AutomaticSize.Y, 1
	local down = make("UIListLayout", { Padding = r.UDim.new(0, 4) }, list)
	down.SortOrder = r.Enum.SortOrder.LayoutOrder
	local pool: { any } = {}
	for i = 1, o.count do
		local f = make("Frame", { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = i }, list) -- ROW
		f.Name, f.Visible = `Row{i}`, false
		make("UICorner", { CornerRadius = r.UDim.new(0, tk.radius.small) }, f)
		local edge = make("UIStroke", { Thickness = tk.stroke.regular }, f)
		local pad = r.UDim.new(0.02, 0)
		make("UIPadding", { PaddingLeft = pad, PaddingRight = pad }, f)
		local across = make("UIListLayout", { Padding = r.UDim.new(0.03, 0) }, f)
		across.FillDirection, across.SortOrder =
			r.Enum.FillDirection.Horizontal, r.Enum.SortOrder.LayoutOrder
		across.VerticalAlignment = r.Enum.VerticalAlignment.Center
		local disc = make("Frame", { Size = UDim2.fromScale(0.14, 0.84), LayoutOrder = 1 }, f)
		make("UICorner", { CornerRadius = r.UDim.new(0.5, 0) }, disc)
		make("UIStroke", { Color = hex("ink"), Thickness = tk.stroke.hairline }, disc)
		local rank = text("TextLabel", "number", disc, { Size = UDim2.fromScale(1, 1) })
		local name = text("TextLabel", "label", f, { Size = UDim2.fromScale(0.5, 1) })
		name.LayoutOrder, name.TextTruncate = 2, r.Enum.TextTruncate.AtEnd
		name.TextXAlignment = r.Enum.TextXAlignment.Left
		local score = text("TextLabel", "number", f, { Size = UDim2.fromScale(0.27, 1) })
		score.LayoutOrder, score.TextXAlignment = 3, r.Enum.TextXAlignment.Right
		pool[i] = { frame = f, edge = edge, disc = disc, rank = rank, name = name, score = score }
	end

	-- Draws HubBoards.rows into the pool; unused strips hide. `fresh` pops the shown rows in.
	local function draw(rows: { any }, rankText: (number) -> string, fresh: boolean, delay: any)
		for i, slot in pool do
			local row = rows[i]
			slot.frame.Visible = row ~= nil
			if row then
				local medal = row.medal and LeaderRows.MEDAL[row.medal]
				slot.disc.BackgroundTransparency = if medal then 0 else 1
				slot.disc.BackgroundColor3 = hex(medal or "paper")
				slot.rank.Text, slot.name.Text, slot.score.Text =
					rankText(row.rank), row.name, row.score
				slot.frame.BackgroundColor3 = hex(if row.me then "sky" else "paper")
				slot.edge.Color = hex(if row.me then "accent" else "kraft")
				if fresh then
					delay(i * LeaderRows.STAGGER, function()
						env.motion.scale(slot.frame, "open")
					end)
				end
			end
		end
	end

	return { list = list, rows = pool, draw = draw, kit = kit }
end

return LeaderRows
