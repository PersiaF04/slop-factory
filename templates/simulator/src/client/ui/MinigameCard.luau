--!strict
-- MinigameCard (#1770 U5, part 1/2): the pre-game card shown when a player arrives at a
-- minigame — name and pitch, their best and three star slots, a level bar (MinigameStats),
-- the next window's countdown while closed and a big Play (an intent through deps). Pure
-- render, deps injected. Part 2 adds the weekly top 5 and the landscape two-column fit.
local MinigameCard = {}

-- Theme token names (#1837: UI colours come from tokens), resolved against env.tokens.
MinigameCard.INK, MinigameCard.SKY = "ink", "sky"
MinigameCard.PLAY, MinigameCard.GOLD, MinigameCard.DIM = "accent", "premium", "skyDeep"

MinigameCard.TEXT = table.freeze({
	best = "Best %d",
	level = "Level %d",
	play = "Play",
	star = "★",
	starOff = "☆",
})
export type Opts = {
	stats: any, -- shared/MinigameStats (progress, level)
	session: any, -- shared/MinigameSession (opensIn)
	play: () -> (),
	tap: (button: any, fn: () -> ()) -> (),
	font: any,
}
export type View = {
	name: string,
	pitch: string,
	best: number,
	stars: number,
	xp: number,
	open: boolean,
	left: number?, -- seconds until it opens, while closed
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
		Size = UDim2.fromOffset(370, 350), -- device-check: ignore (px card; part 2 fits it to the screen)
		BackgroundColor3 = hex(MinigameCard.SKY),
	}, nil)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 18) }, root)
	make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 2 }, root)
	local title = label(rbx, o, ink, root, "Title", s(0.04, 0.03), s(0.92, 0.14), 26)
	local pitch = label(rbx, o, ink, root, "Pitch", s(0.04, 0.16), s(0.92, 0.22), 17)
	pitch.TextYAlignment = rbx.Enum.TextYAlignment.Top -- room for two lines, no clip
	local best = label(rbx, o, ink, root, "Best", s(0.04, 0.44), s(0.42, 0.1), 18)
	local stars = {} :: { any }
	for i = 1, 3 do
		local glyph =
			label(rbx, o, ink, root, `Star{i}`, s(0.5 + (i - 1) * 0.16, 0.42), s(0.14, 0.12), 40)
		glyph.TextXAlignment, glyph.TextYAlignment =
			rbx.Enum.TextXAlignment.Center, rbx.Enum.TextYAlignment.Center
		glyph.Text = MinigameCard.TEXT.starOff
		glyph.TextColor3 = hex(MinigameCard.DIM)
		stars[i] = glyph
	end
	local level = label(rbx, o, ink, root, "Level", s(0.04, 0.57), s(0.5, 0.09), 16)
	local bar = make(rbx, "Frame", {
		Name = "Bar",
		Position = s(0.04, 0.68), -- device-check: ignore (level bar in the card)
		Size = s(0.92, 0.07),
		BackgroundColor3 = hex(MinigameCard.INK),
	}, root)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, bar)
	local fill = make(rbx, "Frame", {
		Name = "Fill",
		Size = s(0, 1),
		BackgroundColor3 = hex(MinigameCard.GOLD),
	}, bar)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, fill)
	local chip = label(rbx, o, ink, root, "Chip", s(0.04, 0.77), s(0.92, 0.19), 18) -- full width: it carries the closed state alone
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
	}, root)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, play)
	make(rbx, "UISizeConstraint", { MinSize = Vector2.new(44, 44) }, play) -- the touch floor
	local go = label(rbx, o, ink, play, "Label", s(0.1, 0.1), s(0.8, 0.8), 30)
	go.TextXAlignment, go.Text = rbx.Enum.TextXAlignment.Center, MinigameCard.TEXT.play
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
	end
	return card
end

return table.freeze(MinigameCard)
