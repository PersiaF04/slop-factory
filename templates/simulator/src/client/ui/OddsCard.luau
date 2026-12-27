--!strict
-- OddsCard (#1208, part of #1175): a paid egg's odds on a paper card before the player pays:
-- an ink title strip (a luck chip while luck runs), then a row per rarity or critter: a crooked
-- paper tag in its colour, a kraft track whose fill wipes to its share (Motion; reduced motion
-- snaps) and the exact percent. Mode "direct" (OddsBoard.mode, PolicyService-restricted) leads
-- with a gold note that direct buys replace hatching; "hidden" hides the card. Built once:
-- card.set(board, mode, luck) reuses pooled rows and makes no connections.
local OddsCard = {}
OddsCard.ROW = { size = 34, phone = 30 } -- px per row at UIScale 1, the tag's tap-free height

function OddsCard.new(d: any): any
	local rbx, Theme, Text, Enum = d.rbx, d.Theme, d.Text, d.rbx.Enum
	local tokens, hex, UDim2, UDim = Theme.base, rbx.Color3.fromHex, rbx.UDim2, rbx.UDim
	local small, hair = Theme.radius.small, Theme.stroke.hairline
	local height = if d.phone then OddsCard.ROW.phone else OddsCard.ROW.size
	local function new(class: string, props: { [string]: any }, parent: any?): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	-- A paper surface: a frame on a token colour (nil: clear), rounded, with an ink edge.
	local function sheet(props: { [string]: any }, parent: any?, r: number, edge: number?): any
		local f = new("Frame", props, parent)
		new("UICorner", { CornerRadius = UDim.new(0, r) }, f)
		if edge then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = edge }, f)
		end
		return f
	end
	local function text(role: string, props: { [string]: any }, parent: any): any
		props.BackgroundTransparency, props.TextTruncate = 1, Enum.TextTruncate.AtEnd
		props.FontFace, props.TextSize = Theme.font(role, rbx.Font, Enum), Theme.size(role, d.phone)
		return new("TextLabel", props, parent)
	end
	local function stack(parent: any, fill: string, gap: number, pad: number)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection[fill],
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}, parent)
		local u = UDim.new(0, pad)
		new(
			"UIPadding",
			{ PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u },
			parent
		)
	end
	local grow = { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }

	-- The cream card, growing with its rows; the ink title strip with the luck chip at its end.
	local root = sheet(table.clone(grow), nil, Theme.radius.large, Theme.stroke.regular)
	root.Name, root.BackgroundColor3 = "OddsCard", hex(tokens.paper)
	stack(root, "Vertical", 6, 10)
	local strip = sheet({ Name = "Title", Size = UDim2.new(1, 0, 0, height + 6) }, root, small)
	strip.BackgroundColor3, strip.LayoutOrder = hex(tokens.ink), 1
	local title = text("label", {
		Size = UDim2.fromScale(0.7, 1),
		Position = UDim2.fromScale(0.04, 0), -- device-check: ignore (inside the title strip)
		TextColor3 = hex(tokens.chalk),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, strip)
	local luck = sheet({
		Name = "Luck",
		AnchorPoint = rbx.Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.98, 0.5), -- device-check: ignore (the chip's end of the strip)
		Size = UDim2.fromScale(0.24, 0.72),
		BackgroundColor3 = hex(tokens.premium),
	}, strip, small, hair)
	local onGold = hex(Theme.textOn(tokens, "premium"))
	local luckText = text("label", { Size = UDim2.fromScale(1, 1), TextColor3 = onGold }, luck)

	-- The restricted note: direct buys replace hatching for this player (PolicyService).
	local note = sheet(table.clone(grow), root, small, hair)
	note.Name, note.BackgroundColor3, note.LayoutOrder = "Direct", hex(tokens.premium), 2
	stack(note, "Vertical", 2, 6)
	for i, line in { { "label", Text.direct }, { "body", Text.directNote } } do
		local l = text(line[1], table.clone(grow), note)
		l.Text, l.TextColor3, l.LayoutOrder, l.TextWrapped = line[2], onGold, i, true
		l.TextTruncate = Enum.TextTruncate.None
	end

	-- The foot: the board's pity line (`board.foot`), under the rows.
	local foot = text("body", table.clone(grow), root)
	foot.Name, foot.LayoutOrder, foot.TextWrapped = "Foot", 999, true
	foot.TextColor3 = hex(Theme.textOn(tokens, "paper"))

	local rows: { any } = {}
	local function row(i: number): any -- built the first time a table is this long, then reused
		if rows[i] then
			return rows[i]
		end
		local r = new("Frame", { Name = `Row{i}`, Size = UDim2.new(1, 0, 0, height) }, root)
		r.BackgroundTransparency, r.LayoutOrder = 1, 10 + i
		stack(r, "Horizontal", 8, 0)
		local tag = sheet({ Name = "Tag", Size = UDim2.fromScale(0.36, 0.86) }, r, small, hair)
		tag.Rotation = -3 -- a paper tag, pinned a little crooked
		local track = sheet({ Name = "Track", Size = UDim2.fromScale(0.36, 0.4) }, r, small, hair)
		track.BackgroundColor3, track.ClipsDescendants = hex(tokens.kraft), true
		local pct = text("number", { Name = "Percent", Size = UDim2.fromScale(0.22, 1) }, r)
		pct.TextColor3, pct.TextXAlignment =
			hex(Theme.textOn(tokens, "paper")), Enum.TextXAlignment.Right
		rows[i] = {
			frame = r,
			tag = tag,
			word = text("label", { Name = "Word", Size = UDim2.fromScale(1, 1) }, tag),
			fill = sheet({ Name = "Fill", Size = UDim2.fromScale(0, 1) }, track, small),
			pct = pct,
		}
		return rows[i]
	end

	local card = { root = root }
	function card.set(board: any, mode: string, boost: number?)
		root.Visible, note.Visible = mode ~= "hidden", mode == "direct"
		title.Text = string.format(Text.title, board.name)
		foot.Visible, foot.Text = board.foot ~= nil, board.foot or ""
		luck.Visible = (boost or 1) > 1
		luckText.Text = string.format(Text.luck, tostring(boost or 1))
		for i, data in board.rows do
			local r, colour = row(i), if data.secret then tokens.ink else d.tint(data)
			r.frame.Visible, r.word.Text, r.pct.Text = true, data.name, data.percent
			r.tag.BackgroundColor3, r.fill.BackgroundColor3 = hex(colour), hex(colour)
			local ink = Theme.contrast(tokens.ink, colour) >= Theme.contrast(tokens.chalk, colour)
			r.word.TextColor3 = hex(if ink then tokens.ink else tokens.chalk)
			d.motion.tween(r.fill, "wipe", { Size = UDim2.fromScale(data.fill, 1) }) -- gated: snaps
		end
		for i = #board.rows + 1, #rows do
			rows[i].frame.Visible = false
		end
	end
	return card
end

return OddsCard
