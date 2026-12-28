--!strict
-- MinigameCard (#1770 U5): the pre-game card shown when a player arrives at a minigame — its
-- name and pitch, the player's best and three star slots, a level bar (MinigameStats), the
-- next window's countdown while closed, a big Play (an intent through deps) and this week's
-- top 5 (an empty state until the board lane supplies rows). Pure render, deps injected.
-- fit() stacks the board under the body on a 390 px portrait phone and puts it beside it in
-- an 844x390 landscape.
local MinigameCard = {}

-- Theme token names (#1837: UI colours come from tokens), resolved against env.tokens.
MinigameCard.INK, MinigameCard.SKY = "ink", "sky"
MinigameCard.PLAY, MinigameCard.GOLD, MinigameCard.DIM = "accent", "premium", "skyDeep"
MinigameCard.WIDE = 520 -- px of card width for the landscape two-column layout

MinigameCard.TEXT = table.freeze({
	best = "Best %d",
	level = "Level %d",
	play = "Play",
	top = "Top 5 this week",
	none = "No runs yet this week",
	rank = "#%d  %s",
	star = "★",
	starOff = "☆",
})
-- Medal tones for the weekly board's top three; ME is the player's own row's wash.
MinigameCard.MEDALS = table.freeze({ "premium", "chalk", "kraft" }) -- gold, silver, bronze tokens
MinigameCard.ME = "premium" -- the own-row wash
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
local function label(
	rbx: any,
	o: Opts,
	ink: any,
	parent: any,
	name: string,
	at: any,
	size: any,
	max: number
)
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
	make(rbx, "UIStroke", { Color = ink, Thickness = 1.5 }, text)
	return text
end
function MinigameCard.new(env: { rbx: any, tokens: { [string]: string } }, o: Opts)
	local rbx, tokens = env.rbx, env.tokens
	local function hex(token: string): any
		return rbx.Color3.fromHex(tokens[token])
	end
	local ink = hex(MinigameCard.INK)
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local s = UDim2.fromScale
	local root = make(rbx, "Frame", {
		Name = "MinigameCard",
		Size = UDim2.fromOffset(370, 430), -- device-check: ignore (px card; fit() sizes it to the screen)
		BackgroundColor3 = hex(MinigameCard.SKY),
	}, nil)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 18) }, root)
	make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 2 }, root)
	local body = make(rbx, "Frame", {
		Name = "Body",
		Size = s(1, 0.58),
		BackgroundTransparency = 1,
	}, root)
	local title = label(rbx, o, ink, body, "Title", s(0.04, 0.03), s(0.92, 0.14), 26)
	local pitch = label(rbx, o, ink, body, "Pitch", s(0.04, 0.16), s(0.92, 0.22), 17)
	pitch.TextYAlignment = rbx.Enum.TextYAlignment.Top -- room for two lines, no clip
	local best = label(rbx, o, ink, body, "Best", s(0.04, 0.44), s(0.42, 0.1), 18)
	local stars = {} :: { any }
	for i = 1, 3 do
		local glyph =
			label(rbx, o, ink, body, `Star{i}`, s(0.5 + (i - 1) * 0.16, 0.42), s(0.14, 0.12), 40)
		glyph.TextXAlignment, glyph.TextYAlignment =
			rbx.Enum.TextXAlignment.Center, rbx.Enum.TextYAlignment.Center
		glyph.Text = MinigameCard.TEXT.starOff
		glyph.TextColor3 = hex(MinigameCard.DIM)
		stars[i] = glyph
	end
	local level = label(rbx, o, ink, body, "Level", s(0.04, 0.57), s(0.5, 0.09), 16)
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
	local chip = label(rbx, o, ink, body, "Chip", s(0.04, 0.77), s(0.92, 0.19), 18) -- full width: it carries the closed state alone
	chip.BackgroundTransparency = 0 -- >= 44 pt even in the shorter portrait body
	chip.BackgroundColor3 = hex(MinigameCard.INK)
	chip.TextXAlignment = rbx.Enum.TextXAlignment.Center
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, chip)
	local play = make(rbx, "TextButton", {
		Name = "Play",
		Position = UDim2.new(0.52, 0, 0.77, 0), -- device-check: ignore (Play button in the card)
		Size = s(0.44, 0.19), -- above the 44 pt touch floor
		BackgroundColor3 = hex(MinigameCard.PLAY),
		AutoButtonColor = true,
		Text = "",
	}, body)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, play)
	make(rbx, "UISizeConstraint", { MinSize = Vector2.new(44, 44) }, play) -- the touch floor
	local go = label(rbx, o, ink, play, "Label", s(0.1, 0.1), s(0.8, 0.8), 30)
	go.TextXAlignment, go.Text = rbx.Enum.TextXAlignment.Center, MinigameCard.TEXT.play
	local weekly = make(rbx, "Frame", {
		Name = "Weekly",
		Position = s(0.03, 0.6), -- device-check: ignore (the card's board, fit() places it)
		Size = s(0.94, 0.38),
		BackgroundColor3 = hex("paper"),
	}, root)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, weekly)
	local top = label(rbx, o, ink, weekly, "Top", s(0.06, 0.04), s(0.88, 0.15), 17)
	top.Text, top.TextXAlignment = MinigameCard.TEXT.top, rbx.Enum.TextXAlignment.Center
	local none = label(rbx, o, ink, weekly, "None", s(0.06, 0.36), s(0.88, 0.3), 16)
	none.Text, none.TextXAlignment = MinigameCard.TEXT.none, rbx.Enum.TextXAlignment.Center
	local rows = {} :: { any }
	for i = 1, 5 do
		local row = make(rbx, "Frame", {
			Name = `Row{i}`,
			Position = s(0.06, 0.18 + i * 0.15), -- device-check: ignore (board rows)
			Size = s(0.88, 0.14),
			BackgroundTransparency = 1,
		}, weekly)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 6) }, row) -- the own-row wash
		local gutter = 0.02
		if i <= 3 then -- a medal dot in a fixed left gutter, clear of the rank text
			gutter = 0.09
			local medal = make(rbx, "Frame", {
				Name = "Medal",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = s(0.02, 0.5), -- device-check: ignore (inside the row's left gutter)
				Size = UDim2.fromOffset(12, 12), -- device-check: ignore (the dot's px size)
				BackgroundColor3 = hex(MinigameCard.MEDALS[i]),
			}, row)
			make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, medal)
			make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 1 }, medal)
		end
		-- The name lane is wide (a wrapped name clipped to nothing in the narrow board)
		-- and the score keeps its own right lane; neither can cover the other.
		local text = label(rbx, o, ink, row, "Text", s(gutter, 0), s(0.68 - gutter, 1), 15)
		text.TextColor3 = hex(MinigameCard.INK) -- dark rows read on the cream board
		text.UIStroke.Enabled = false
		text.TextWrapped = false -- clip a truly long name; never wrap it out of view
		local score = label(rbx, o, ink, row, "Score", s(0.72, 0), s(0.26, 1), 15)
		score.TextColor3 = hex(MinigameCard.INK)
		score.UIStroke.Enabled = false
		score.TextWrapped = false
		score.TextXAlignment = rbx.Enum.TextXAlignment.Right -- its own lane: never clipped by the rank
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
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = s(0.5, 0), -- device-check: ignore (on the card's top edge)
		Size = UDim2.fromOffset(56, 56), -- device-check: ignore (the medallion's px size)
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
			local lit = i <= v.stars
			stars[i].Text = if lit then MinigameCard.TEXT.star else MinigameCard.TEXT.starOff
			stars[i].TextColor3 = hex(if lit then MinigameCard.GOLD else MinigameCard.DIM)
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
				rows[i].Text.Text = string.format(MinigameCard.TEXT.rank, i, row.name)
				rows[i].Score.Text = tostring(row.score)
				rows[i].BackgroundTransparency = if row.me then 0 else 1
				rows[i].BackgroundColor3 = hex(MinigameCard.ME)
			end
		end
		none.Visible = #list == 0
	end
	-- Stacked on a portrait phone; the board moves beside the body once there's room.
	function card.fit(w: number, h: number)
		if w > MinigameCard.WIDE then
			root.Size = UDim2.fromOffset(math.min(560, w - 24), math.min(350, h - 24)) -- device-check: ignore (screen fit)
			body.Size = s(0.55, 1)
			weekly.Position, weekly.Size = s(0.56, 0.04), s(0.41, 0.92) -- device-check: ignore (card fit)
		else
			root.Size = UDim2.fromOffset(math.min(370, w - 24), math.min(430, h - 24)) -- device-check: ignore (screen fit)
			body.Size = s(1, 0.58)
			weekly.Position, weekly.Size = s(0.03, 0.6), s(0.94, 0.38) -- device-check: ignore (card fit)
		end
	end
	return card
end

return table.freeze(MinigameCard)
