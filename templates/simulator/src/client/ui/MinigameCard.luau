--!strict
-- MinigameCard (#1770 U5, part 1/2): the pre-game card shown when a player arrives at a
-- minigame — name and pitch, their best and three star slots, a level bar (MinigameStats),
-- the next window's countdown while closed and a big Play (an intent through deps). Pure
-- render, deps injected. Part 2 adds the weekly top 5 and the landscape two-column fit.
local MinigameCard = {}

MinigameCard.INK, MinigameCard.SKY = "#1e223c", "#2fd4ee"
MinigameCard.PLAY, MinigameCard.GOLD, MinigameCard.DIM = "#ff5c5c", "#ffd43b", "#8f97c4"

MinigameCard.TEXT = table.freeze({
	best = "Best %d",
	level = "Level %d",
	play = "Play",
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

function MinigameCard.new(env: { rbx: any }, o: Opts)
	local rbx, hex, s = env.rbx, env.rbx.Color3.fromHex, env.rbx.UDim2.fromScale
	local root = make(rbx, "Frame", {
		Name = "MinigameCard",
		Size = rbx.UDim2.fromOffset(370, 350),
		BackgroundColor3 = hex(MinigameCard.SKY),
	}, nil)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 18) }, root)
	make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 2 }, root)
	local title = label(rbx, o, root, "Title", s(0.04, 0.03), s(0.92, 0.14), 26)
	local pitch = label(rbx, o, root, "Pitch", s(0.04, 0.19), s(0.92, 0.15), 17)
	local best = label(rbx, o, root, "Best", s(0.04, 0.4), s(0.42, 0.1), 18)
	local stars = {} :: { any }
	for i = 1, 3 do
		stars[i] = make(rbx, "Frame", {
			Name = `Star{i}`,
			Position = s(0.5 + (i - 1) * 0.16, 0.4), -- device-check: ignore (star slots in the card)
			Size = s(0.14, 0.1),
		}, root)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, stars[i])
		make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 1.5 }, stars[i])
	end
	local level = label(rbx, o, root, "Level", s(0.04, 0.54), s(0.5, 0.09), 16)
	local bar = make(rbx, "Frame", {
		Name = "Bar",
		Position = s(0.04, 0.65), -- device-check: ignore (level bar in the card)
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
	local chip = label(rbx, o, root, "Chip", s(0.04, 0.77), s(0.44, 0.19), 18)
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
	local go = label(rbx, o, play, "Label", s(0.1, 0.1), s(0.8, 0.8), 30)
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
			stars[i].BackgroundColor3 =
				hex(if i <= v.stars then MinigameCard.GOLD else MinigameCard.DIM)
		end
		local need, span = o.stats.progress(v.xp)
		level.Text = string.format(MinigameCard.TEXT.level, o.stats.level(v.xp))
		fill.Size = s(if span > 0 then 1 - need / span else 1, 1)
		chip.Visible = not v.open
		if not v.open then
			chip.Text = o.session.opensIn(v.left)
		end
		play.BackgroundColor3 = hex(if v.open then MinigameCard.PLAY else MinigameCard.DIM)
	end
	return card
end

return table.freeze(MinigameCard)
