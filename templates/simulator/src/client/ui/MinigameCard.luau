--!strict
-- MinigameCard (#1770 U5): the pre-game card shown when a player arrives at a minigame — its
-- name and pitch, the player's best and three star slots, a level bar (MinigameStats), the
-- next window's countdown while closed, a big Play (an intent through deps) and this week's
-- top 5 (an empty state until the board lane supplies rows). Pure render, deps injected.
-- fit() stacks the board under the body on a 390 px portrait phone and puts it beside it in
-- an 844x390 landscape.
local MinigameCard = {}

MinigameCard.INK, MinigameCard.SKY = "#1e223c", "#2fd4ee"
MinigameCard.PLAY, MinigameCard.GOLD, MinigameCard.DIM = "#ff5c5c", "#ffd43b", "#8f97c4"
MinigameCard.WIDE = 520 -- px of card width for the landscape two-column layout

MinigameCard.TEXT = table.freeze({
	best = "Best %d",
	level = "Level %d",
	play = "Play",
	top = "Top 5 this week",
	none = "No runs yet this week",
	row = "#%d  %s  %d",
})
-- Medal tones for the weekly board's top three; ME is the player's own row's wash.
MinigameCard.MEDALS = table.freeze({ "#ffd43b", "#d0d5e8", "#e0a458" })
MinigameCard.ME = "#ffe9a8"
export type Opts = {
	stats: any, -- shared/MinigameStats (progress, level)
	session: any, -- shared/MinigameSession (opensIn)
	play: () -> (),
	tap: (button: any, fn: () -> ()) -> (),
	font: any,
	icon: ((name: string) -> any)?, -- an IconArt frame for an Icons.ART name
}
export type View = {
	name: string,
	pitch: string,
	best: number,
	stars: number,
	xp: number,
	open: boolean,
	left: number?, -- seconds until it opens, while closed
	icon: string?, -- the minigame's Icons.ART name; nil: no medallion
	weekly: { any }?, -- { name = .., score = .., me? } rows, top 5; nil or {}: the empty state
}
local function make(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local item = rbx.Instance.new(class)
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end
local function label(rbx: any, o: Opts, parent: any, name: string, at: any, size: any, max: number)
	local text = make(rbx, "TextLabel", {
		Name = name,
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		FontFace = o.font,
		TextColor3 = rbx.Color3.new(1, 1, 1),
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, parent)
	make(rbx, "UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = max }, text)
	make(rbx, "UIStroke", { Color = rbx.Color3.fromHex(MinigameCard.INK), Thickness = 1.5 }, text)
	return text
end
-- A five-point star built from Frames (house art: no images): five clipped windows radiating
-- from the centre at 72°, each holding a 45°-rotated square whose upper half shows as the
-- spike, plus a hub covering the middles. Drawn twice: an ink rim behind, `fill` on top.
local function star(rbx: any, hex: (string) -> any, parent: any, name: string, fill: string): any
	local s, host =
		rbx.UDim2.fromScale, make(rbx, "Frame", {
			Name = name,
			Size = rbx.UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, parent)
	make(rbx, "UIAspectRatioConstraint", { AspectRatio = 1 }, host)
	local fills = {} :: { any }
	local function layer(kind: string, tone: string, w: number, reach: number, out: number)
		local box = make(rbx, "Frame", {
			Name = kind,
			Size = s(1, 1),
			BackgroundTransparency = 1,
		}, host)
		for k = 0, 4 do
			local a = math.rad(k * 72)
			local window = make(rbx, "Frame", {
				Name = `Spike{k + 1}`,
				AnchorPoint = rbx.Vector2.new(0.5, 1),
				Position = s(0.5 + out * math.sin(a), 0.52 - out * math.cos(a)), -- device-check: ignore (star art)
				Size = s(w, reach), -- device-check: ignore (star art)
				Rotation = k * 72,
				BackgroundTransparency = 1,
				ClipsDescendants = true,
			}, box)
			make(rbx, "Frame", {
				Name = "Diamond",
				AnchorPoint = rbx.Vector2.new(0.5, 0.5),
				Position = s(0.5, 1), -- device-check: ignore (centre on the window's base line)
				Size = s(1.414 * reach / w, 1.414 * reach / w), -- device-check: ignore (apex reaches the window top)
				SizeConstraint = rbx.Enum.SizeConstraint.RelativeXX,
				Rotation = 45,
				BorderSizePixel = 0,
				BackgroundColor3 = hex(tone),
			}, window)
			if kind == "Face" then
				table.insert(fills, window.Diamond)
			end
		end
		local hub = make(rbx, "Frame", {
			Name = "Hub",
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Position = s(0.5, 0.52), -- device-check: ignore (star art)
			Size = s(0.16, 0.16), -- device-check: ignore (star art)
			BackgroundColor3 = hex(tone),
		}, box)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, hub)
		if kind == "Face" then
			table.insert(fills, hub)
		end
	end
	layer("Edge", MinigameCard.INK, 0.26, 0.5, 0.02)
	layer("Face", fill, 0.2, 0.46, 0.0)
	return { host = host, fills = fills }
end

function MinigameCard.new(env: { rbx: any }, o: Opts)
	local rbx, hex, s = env.rbx, env.rbx.Color3.fromHex, env.rbx.UDim2.fromScale
	local root = make(rbx, "Frame", {
		Name = "MinigameCard",
		Size = rbx.UDim2.fromOffset(370, 430),
		BackgroundColor3 = hex(MinigameCard.SKY),
	}, nil)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 18) }, root)
	make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 2 }, root)
	local body = make(rbx, "Frame", {
		Name = "Body",
		Size = s(1, 0.58),
		BackgroundTransparency = 1,
	}, root)
	local title = label(rbx, o, body, "Title", s(0.04, 0.03), s(0.92, 0.14), 26)
	local pitch = label(rbx, o, body, "Pitch", s(0.04, 0.16), s(0.92, 0.22), 17)
	pitch.TextYAlignment = rbx.Enum.TextYAlignment.Top -- room for two lines, no clip
	local best = label(rbx, o, body, "Best", s(0.04, 0.44), s(0.42, 0.1), 18)
	local stars = {} :: { any }
	for i = 1, 3 do
		local slot = make(rbx, "Frame", {
			Name = `Star{i}`,
			Position = s(0.5 + (i - 1) * 0.16, 0.42), -- device-check: ignore (star slots in the card)
			Size = s(0.14, 0.12),
			BackgroundTransparency = 1,
		}, body)
		stars[i] = star(rbx, hex, slot, "Art", MinigameCard.GOLD)
	end
	local level = label(rbx, o, body, "Level", s(0.04, 0.57), s(0.5, 0.09), 16)
	local bar = make(rbx, "Frame", {
		Name = "Bar",
		Position = s(0.04, 0.68), -- device-check: ignore (level bar in the card)
		Size = s(0.92, 0.07),
		BackgroundColor3 = hex(MinigameCard.INK),
	}, body)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, bar)
	local fill = make(rbx, "Frame", {
		Name = "Fill",
		Size = s(0, 1),
		BackgroundColor3 = hex(MinigameCard.GOLD),
	}, bar)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, fill)
	local chip = label(rbx, o, body, "Chip", s(0.04, 0.77), s(0.92, 0.19), 18) -- full width: it carries the closed state alone
	chip.BackgroundTransparency = 0 -- >= 44 pt even in the shorter portrait body
	chip.BackgroundColor3 = hex(MinigameCard.INK)
	chip.TextXAlignment = rbx.Enum.TextXAlignment.Center
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, chip)
	local play = make(rbx, "TextButton", {
		Name = "Play",
		Position = rbx.UDim2.new(0.52, 0, 0.77, 0), -- device-check: ignore (Play button in the card)
		Size = s(0.44, 0.19), -- above the 44 pt touch floor
		BackgroundColor3 = hex(MinigameCard.PLAY),
		AutoButtonColor = true,
		Text = "",
	}, body)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, play)
	local go = label(rbx, o, play, "Label", s(0.1, 0.1), s(0.8, 0.8), 30)
	go.TextXAlignment, go.Text = rbx.Enum.TextXAlignment.Center, MinigameCard.TEXT.play
	local weekly = make(rbx, "Frame", {
		Name = "Weekly",
		Position = s(0.03, 0.6), -- device-check: ignore (the card's board, fit() places it)
		Size = s(0.94, 0.38),
		BackgroundColor3 = hex("#fff6d9"),
	}, root)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, weekly)
	local top = label(rbx, o, weekly, "Top", s(0.06, 0.04), s(0.88, 0.15), 17)
	top.Text, top.TextXAlignment = MinigameCard.TEXT.top, rbx.Enum.TextXAlignment.Center
	local none = label(rbx, o, weekly, "None", s(0.06, 0.36), s(0.88, 0.3), 16)
	none.Text, none.TextXAlignment = MinigameCard.TEXT.none, rbx.Enum.TextXAlignment.Center
	local rows = {} :: { any }
	for i = 1, 5 do
		local row = label(rbx, o, weekly, `Row{i}`, s(0.06, 0.18 + i * 0.15), s(0.88, 0.14), 15)
		row.TextColor3 = hex(MinigameCard.INK) -- dark rows read on the cream board
		row.UIStroke.Enabled = false
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 6) }, row) -- the own-row wash
		if i <= 3 then -- a medal dot inside the row, the text padded past it
			local medal = make(rbx, "Frame", {
				Name = "Medal",
				AnchorPoint = rbx.Vector2.new(0, 0.5),
				Position = s(0.02, 0.5), -- device-check: ignore (inside the row's left gutter)
				Size = rbx.UDim2.fromOffset(12, 12), -- device-check: ignore (the dot's px size)
				BackgroundColor3 = hex(MinigameCard.MEDALS[i]),
			}, row)
			make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, medal)
			make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 1 }, medal)
			make(rbx, "UIPadding", { PaddingLeft = rbx.UDim.new(0, 20) }, row)
		end
		rows[i] = row
	end
	-- Ink, not chalk, everywhere on the cream board.
	for _, gui in { top, none } do
		gui.TextColor3 = hex(MinigameCard.INK)
		gui.UIStroke.Enabled = false
	end
	-- The minigame's medallion rides the card's top edge like a sticker.
	local iconBox = make(rbx, "Frame", {
		Name = "Icon",
		AnchorPoint = rbx.Vector2.new(0.5, 0.5),
		Position = s(0.5, 0), -- device-check: ignore (on the card's top edge)
		Size = rbx.UDim2.fromOffset(56, 56), -- device-check: ignore (the medallion's px size)
		BackgroundTransparency = 1,
		Visible = false,
	}, root)
	local iconName, iconFrame = nil, nil :: any
	local card = { root = root, play = play }
	local open = true
	o.tap(play, function()
		if open then
			o.play()
		end
	end)
	function card.set(v: View)
		open = v.open
		title.Text, pitch.Text = v.name, v.pitch
		best.Text = string.format(MinigameCard.TEXT.best, v.best)
		for i = 1, 3 do
			local tone = if i <= v.stars then MinigameCard.GOLD else MinigameCard.DIM
			for _, g in stars[i].fills do
				g.BackgroundColor3 = hex(tone)
			end
		end
		local need, span = o.stats.progress(v.xp)
		level.Text = string.format(MinigameCard.TEXT.level, o.stats.level(v.xp))
		fill.Size = s(if span > 0 then 1 - need / span else 1, 1)
		chip.Visible = not v.open -- a closed card swaps Play for the widened countdown
		if not v.open then
			chip.Text = o.session.opensIn(v.left)
		end
		play.Visible = v.open -- a dim dead button reads broken; hide it instead
		if v.icon ~= iconName then -- rebuild the medallion only when the game changes
			iconName = v.icon
			if iconFrame then
				iconFrame:Destroy()
				iconFrame = nil
			end
			if v.icon and o.icon then
				iconFrame = o.icon(v.icon)
				iconFrame.Parent = iconBox
			end
		end
		iconBox.Visible = iconFrame ~= nil
		local list: { any } = v.weekly or {}
		for i = 1, 5 do
			local row = list[i]
			rows[i].Visible = row ~= nil
			if row then
				rows[i].Text = string.format(MinigameCard.TEXT.row, i, row.name, row.score)
				rows[i].BackgroundTransparency = if row.me then 0 else 1
				rows[i].BackgroundColor3 = hex(MinigameCard.ME)
			end
		end
		none.Visible = #list == 0
	end
	-- Stacked on a portrait phone; the board moves beside the body once there's room.
	function card.fit(w: number, h: number)
		if w > MinigameCard.WIDE then
			root.Size = rbx.UDim2.fromOffset(math.min(560, w - 24), math.min(350, h - 24))
			body.Size = s(0.55, 1)
			weekly.Position, weekly.Size = s(0.56, 0.04), s(0.41, 0.92) -- device-check: ignore (card fit)
		else
			root.Size = rbx.UDim2.fromOffset(math.min(370, w - 24), math.min(430, h - 24))
			body.Size = s(1, 0.58)
			weekly.Position, weekly.Size = s(0.03, 0.6), s(0.94, 0.38) -- device-check: ignore (card fit)
		end
	end
	return card
end

return table.freeze(MinigameCard)
