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
-- A five-point star built from Frames (house art: no images): five clipped windows radiating
-- from the centre at 72°, each holding a 45°-rotated square whose upper half shows as the
-- spike, plus a hub covering the middles. Drawn twice: an ink rim behind, `fill` on top.
local function star(rbx: any, hex: (string) -> any, parent: any, name: string, fill: string): any
	local UDim2 = rbx.UDim2
	local s = UDim2.fromScale
	local host = make(rbx, "Frame", {
		Name = name,
		Size = s(1, 1),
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
			Size = s(0.24, 0.24), -- device-check: ignore (star art)
			BackgroundColor3 = hex(tone),
		}, box)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, hub)
		if kind == "Face" then
			table.insert(fills, hub)
		end
	end
	layer("Edge", MinigameCard.INK, 0.4, 0.5, 0.04)
	layer("Face", fill, 0.34, 0.46, 0.03)
	return { host = host, fills = fills }
end

function MinigameCard.new(env: { rbx: any }, o: Opts)
	local rbx, hex = env.rbx, env.rbx.Color3.fromHex
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local s = UDim2.fromScale
	local root = make(rbx, "Frame", {
		Name = "MinigameCard",
		Size = UDim2.fromOffset(370, 350), -- device-check: ignore (px card; part 2 fits it to the screen)
		BackgroundColor3 = hex(MinigameCard.SKY),
	}, nil)
	make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 18) }, root)
	make(rbx, "UIStroke", { Color = hex(MinigameCard.INK), Thickness = 2 }, root)
	local title = label(rbx, o, root, "Title", s(0.04, 0.03), s(0.92, 0.14), 26)
	local pitch = label(rbx, o, root, "Pitch", s(0.04, 0.16), s(0.92, 0.22), 17)
	pitch.TextYAlignment = rbx.Enum.TextYAlignment.Top -- room for two lines, no clip
	local best = label(rbx, o, root, "Best", s(0.04, 0.44), s(0.42, 0.1), 18)
	local stars = {} :: { any }
	for i = 1, 3 do
		local slot = make(rbx, "Frame", {
			Name = `Star{i}`,
			Position = s(0.5 + (i - 1) * 0.16, 0.42), -- device-check: ignore (star slots in the card)
			Size = s(0.14, 0.12),
			BackgroundTransparency = 1,
		}, root)
		stars[i] = star(rbx, hex, slot, "Art", MinigameCard.GOLD)
	end
	local level = label(rbx, o, root, "Level", s(0.04, 0.57), s(0.5, 0.09), 16)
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
	local chip = label(rbx, o, root, "Chip", s(0.04, 0.77), s(0.92, 0.19), 18) -- full width: it carries the closed state alone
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
	end
	return card
end

return table.freeze(MinigameCard)
