--!strict
-- The card that opens when an Atlas map node is tapped (#1790 E5): level, type, medallion,
-- kind ribbon, the goal, star glyphs over the star bars, Play + reward preview.
local AtlasLevelCard = {}

AtlasLevelCard.TEXT = table.freeze({
	lvl = "Lv %d",
	play = "Play",
	boss = "BOSS",
	bonus = "BONUS",
	reward = "+%s Breeze",
	bars = "★ %s · ★★ %s · ★★★ %s",
	star = "★",
	starOff = "☆",
})
AtlasLevelCard.REVEAL_STEP = 0.14
local Panel = require("./MinigamesPanel") -- its ICONS table maps a minigame id to Icons.ART
function AtlasLevelCard.revealDelay(index: number): number
	return math.max(0, index - 1) * AtlasLevelCard.REVEAL_STEP
end

-- The three bars a result is read against, as shared/Atlas.stars counts them.
local function bars(g: any): { number }
	local m: { number } = if g.better == "high" then { 1, 1.25, 1.5 } else { 1, 0.85, 0.7 }
	return { g.target * m[1], g.target * m[2], g.target * m[3] }
end

function AtlasLevelCard.new(d: any)
	local rbx = d.rbx
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local hex, s = rbx.Color3.fromHex, UDim2.fromScale
	local tokens, Atlas, fmt = d.tokens, d.Atlas, string.format
	local font = d.Theme.font("heading", rbx.Font, rbx.Enum)
	local abbr = d.abbreviate -- Rules.abbreviate; Roblox can't reach shared/ by relative require
	local NAMES = {} -- d.list is shared/MinigameList: TEXT.rows maps a type id to its name
	for _, r in d.list.TEXT.rows do
		NAMES[r[1]] = r[2]
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function label(parent: any, name: string, at: any, size: any, max: number): any
		local l = new("TextLabel", {
			Name = name,
			Position = at,
			Size = size,
			BackgroundTransparency = 1,
			FontFace = font,
			TextScaled = true,
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextColor3 = hex(tokens.ink),
		}, parent)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = max }, l)
		return l
	end
	local root = new("Frame", {
		Name = "AtlasLevelCard",
		Size = UDim2.fromOffset(344, 420), -- device-check: ignore (fit() sets the card's px)
		BackgroundColor3 = hex(tokens.paper),
	}, d.layer)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, root)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, 12) }, root)
	local ribbon = label(root, "Ribbon", s(0.66, 0.02), s(0.22, 0.07), 18)
	ribbon.BackgroundColor3, ribbon.BackgroundTransparency = hex(tokens.accent), 0
	ribbon.Rotation, ribbon.TextColor3 = -4, hex(tokens.chalk)
	local medal =
		new("Frame", { Name = "Medal", Position = s(0.06, 0.05), Size = s(0.17, 0.14) }, root)
	local lv = label(root, "Lv", s(0.28, 0.04), s(0.4, 0.1), 30)
	local typeName = label(root, "Type", s(0.28, 0.14), s(0.66, 0.07), 18)
	local goal = label(root, "Goal", s(0.06, 0.24), s(0.88, 0.12), 18)
	goal.TextWrapped = true
	local stars = label(root, "Stars", s(0.06, 0.38), s(0.5, 0.09), 30)
	stars.TextTransparency = 1
	local starSlots = {} :: { any }
	for i = 1, 3 do
		local st = label(stars, `Star{i}`, s((i - 1) / 3, 0), s(1 / 3, 1), 30)
		st.TextXAlignment, st.TextColor3 = rbx.Enum.TextXAlignment.Center, hex(tokens.premium)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, st)
		starSlots[i] = st
	end
	local barsLine = label(root, "Bars", s(0.06, 0.47), s(0.88, 0.06), 15)
	local friends = new("Frame", {
		Name = "Friends",
		Position = s(0.06, 0.55),
		Size = s(0.88, 0.26),
		BackgroundTransparency = 1,
	}, root)
	local rows = {} :: { any }
	local tones = { "premium", "chalk" } -- rank disc tones; bronze takes the brown
	for i = 1, 3 do
		local row = new("Frame", {
			Name = `Row{i}`,
			Position = s(0, (i - 1) / 3),
			Size = s(1, 0.94 / 3),
			BackgroundColor3 = hex(tokens.paper),
			Visible = false,
		}, friends)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, 6) }, row)
		new("UIStroke", { Color = hex(tokens.kraft), Thickness = 1 }, row)
		local disc = new("Frame", {
			Name = "Disc",
			Position = s(0.03, 0.1),
			Size = s(0.11, 0.8),
			BackgroundColor3 = hex(tokens[tones[i] or "kraft"]),
		}, row)
		new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, disc)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1 }, disc)
		local rank = label(disc, "Rank", s(0, 0), s(1, 1), 14)
		rank.Text, rank.TextXAlignment = tostring(i), rbx.Enum.TextXAlignment.Center
		local name = label(row, "Name", s(0.19, 0.05), s(0.52, 0.9), 16)
		name.TextTruncate = rbx.Enum.TextTruncate.AtEnd
		local score = label(row, "Score", s(0.72, 0.05), s(0.24, 0.9), 16)
		score.TextXAlignment = rbx.Enum.TextXAlignment.Right
		rows[i] = { frame = row, name = name, score = score }
	end
	local reward = label(root, "Reward", s(0.5, 0.84), s(0.44, 0.12), 20)
	reward.TextColor3 = hex(tokens.premium)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, reward)
	local play = new("TextButton", {
		Name = "Play",
		Position = s(0.06, 0.84),
		Size = s(0.4, 0.12), -- device-check: ignore (on a 420px card the button tops 44px)
		BackgroundColor3 = hex(tokens.accent),
		Text = AtlasLevelCard.TEXT.play,
		FontFace = font,
		TextScaled = true,
		TextColor3 = hex(tokens.chalk),
	}, root)
	new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 22 }, play)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, play)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, 8) }, play)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, play) -- the touch floor

	local api, onPlay = { root = root }, nil :: any
	local revealSeq, delay: any = 0, d.delay or (if task then task.delay else nil)
	function api.set(level: any, v: any)
		local T = AtlasLevelCard.TEXT
		revealSeq += 1
		local seq = revealSeq
		lv.Text = fmt(T.lvl, level.n)
		typeName.Text = NAMES[level.type] or level.type
		ribbon.Visible = level.kind == "boss" or level.kind == "bonus"
		if ribbon.Visible then
			ribbon.Text = T[level.kind]
		end
		for _, c in medal:GetChildren() do
			c:Destroy()
		end
		if d.icon then -- no icon dep: the medallion stays an ink ring rather than throwing
			local art = d.icon(Panel.ICONS[level.type] or "breeze")
			art.Name, art.Parent, art.Size = `Art_{level.type}`, medal, s(1, 1)
		end
		goal.Text = level.goal.text
		local lit = math.clamp(v.stars or 0, 0, 3)
		stars.Text = string.rep(T.star, lit) .. string.rep(T.starOff, 3 - lit)
		local on = v.reveal and d.motion and d.motion.enabled()
		for i, slot in starSlots do
			slot.Text, slot.TextTransparency = if i <= lit then T.star else T.starOff, 0
			if on and i <= lit then
				slot.TextTransparency = 1
				local function pop()
					if seq == revealSeq then
						slot.TextTransparency = 0
						d.motion.scale(slot, "open")
					end
				end
				if i > 1 and delay then
					delay(AtlasLevelCard.revealDelay(i), pop)
				else
					pop()
				end
			end
		end
		local b = bars(level.goal)
		barsLine.Text = fmt(T.bars, abbr(b[1]), abbr(b[2]), abbr(b[3]))
		for i = 1, 3 do
			local f = v.friends and v.friends[i]
			rows[i].frame.Visible = f ~= nil
			if f then
				rows[i].name.Text, rows[i].score.Text = f.name, abbr(f.score)
				rows[i].frame.BackgroundColor3 = hex(if f.me then tokens.premium else tokens.paper)
			end
		end
		reward.Text = fmt(T.reward, abbr(Atlas.reward(level, 3, v.held or 0)))
	end
	function api.fit(w: number, _h: number)
		local land = w > 600
		root.Size = UDim2.fromOffset( -- device-check: ignore (the card's px for this viewport)
			if land then math.min(w - 24, 560) else math.min(w - 24, 344),
			if land then 320 else 420
		) -- device-check: ignore (the card's px for this viewport)
		-- Landscape: the friends' best rides a right column beside the stars.
		if land then
			friends.Position, friends.Size = s(0.55, 0.24), s(0.4, 0.5)
		else
			friends.Position, friends.Size = s(0.06, 0.55), s(0.88, 0.26)
		end
	end
	function api.onPlay(fn: any)
		onPlay = fn
	end
	local fire = function()
		if onPlay then
			onPlay()
		end
	end
	if d.tap then
		d.tap(play, fire)
	else
		play.Activated:Connect(fire)
	end
	return api
end

return table.freeze(AtlasLevelCard)
