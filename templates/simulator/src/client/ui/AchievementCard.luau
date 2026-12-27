--!strict
-- AchievementCard (#1201, part of #1175): the achievement toast's paper card. A cream face on
-- lifted kraft stock, a bold ink edge, a spine in the kind's colour, its paper-cut medallion
-- (Achievements.art via IconArt), then a kicker, title and description in fixed-size Theme type
-- (wrapped on a portrait phone, never TextScaled). Built once with one medallion per kind, so a
-- toast creates nothing. show() drops it in, bumps the medallion and sweeps a shine across it;
-- gated motion (reduced motion or Lite) lands it at once.
--   local card = AchievementCard.new(env, { theme = Theme, rules = Achievements, phone = phone })
--   card.root.Parent = layers.get("FX"); Fit.apply(card.root, Slots.achievement)
local IconArt = require("./IconArt")

local AchievementCard = {}

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/NumberSequence/Font/Enum
	motion: any, -- env.motion
}

function AchievementCard.new(env: Env, o: { theme: any, rules: any, phone: boolean?, tokens: any? })
	local rbx, motion, Theme, rules = env.rbx, env.motion, o.theme, o.rules
	local UDim2, t = rbx.UDim2, o.tokens or Theme.base
	local ink = rbx.Color3.fromHex(Theme.textOn(t, "paper"))
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function fill(class: string, parent: any, name: string, token: string?, r: number?): any
		local f =
			new(class, parent, { Name = name, Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 })
		f.BackgroundTransparency = if token then 0 else 1
		f.BackgroundColor3 = rbx.Color3.fromHex(t[token or "paper"])
		if r then
			new("UICorner", f, { CornerRadius = rbx.UDim.new(0, r) })
		end
		return f
	end
	local function list(parent: any, dir: string, gap: number)
		new("UIListLayout", parent, {
			FillDirection = rbx.Enum.FillDirection[dir],
			VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
			Padding = rbx.UDim.new(0, gap),
			SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		})
	end
	local root = fill("Frame", nil, "AchievementToast")
	root.Visible = false
	local card = fill("Frame", root, "Card")
	new("UISizeConstraint", card, { MaxSize = rbx.Vector2.new(460, 120) })
	card.AnchorPoint = rbx.Vector2.new(0.5, 0)
	local home, above = UDim2.fromScale(0.5, 0), UDim2.fromScale(0.5, -1.2)
	card.Position = home -- device-check: ignore (inside the slot-placed toast)
	-- Kraft card stock peeking under a cream face, a bold ink edge, a kind-coloured spine.
	local back = fill("Frame", card, "Back", "kraft", Theme.radius.large)
	back.Position = UDim2.fromOffset(0, 4) -- device-check: ignore (the lifted card's lip)
	local face = fill("Frame", card, "Face", "paper", Theme.radius.large)
	new("UIStroke", face, { Color = rbx.Color3.fromHex(t.ink), Thickness = Theme.stroke.bold })
	local spine = fill("Frame", face, "Spine", "accent", Theme.radius.small)
	spine.Size = UDim2.new(0, 10, 1, 0)
	local shine = fill("Frame", face, "Shine", "chalk", Theme.radius.large)
	shine.ZIndex = 3
	local K = rbx.NumberSequenceKeypoint -- a narrow chalk band, clear either side
	local band = { K.new(0, 1), K.new(0.45, 1), K.new(0.5, 0.55), K.new(0.55, 1), K.new(1, 1) }
	local sweep =
		new("UIGradient", shine, { Rotation = 20, Transparency = rbx.NumberSequence.new(band) })
	sweep.Offset = rbx.Vector2.new(1, 0)
	local row = fill("Frame", face, "Row")
	new("UIPadding", row, { PaddingLeft = rbx.UDim.new(0, 18), PaddingRight = rbx.UDim.new(0, 12) })
	list(row, "Horizontal", 10)
	local medal = fill("Frame", row, "Medal")
	medal.Size = UDim2.fromScale(0.9, 0.9)
	new("UIAspectRatioConstraint", medal, {})
	local icons = {}
	for _, kind in { "badge", "egg", "rebirth", "zone" } do
		local icon =
			IconArt.new({ rbx = rbx, motion = motion, theme = Theme, tokens = t }, rules.art(kind))
		icon.frame.Size, icon.frame.Visible, icon.frame.Parent = UDim2.fromScale(1, 1), false, medal
		icons[kind] = icon
	end
	local words = fill("Frame", row, "Words")
	words.Size, words.LayoutOrder = UDim2.fromScale(0, 1), 1
	new("UIFlexItem", words, { FlexMode = rbx.Enum.UIFlexMode.Fill }) -- the width the medal leaves
	list(words, "Vertical", 0)
	local function line(name: string, role: string, order: number): any
		return new("TextLabel", words, {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = rbx.Enum.AutomaticSize.Y,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, o.phone),
			TextColor3 = ink,
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextWrapped = true, -- a portrait phone wraps the description; landscape fits it
			TextTruncate = rbx.Enum.TextTruncate.AtEnd,
			LayoutOrder = order,
		})
	end
	local kicker, title = line("Kicker", "label", 0), line("Title", "heading", 1)
	local text = line("Text", "body", 2)

	local shown = nil :: any
	local api = { root = root }
	-- Paint `def` (an Achievements.list entry) and drop the card in.
	function api.show(def: any)
		if shown then
			shown.frame.Visible = false
		end
		shown = icons[def.kind] or icons.badge
		shown.frame.Visible = true
		kicker.Text = rules.TEXT[if def.kind == "badge" then "badge" else "unlocked"]
		title.Text, text.Text = def.title, def.text
		spine.BackgroundColor3 = rbx.Color3.fromHex(t[rules.art(def.kind).chit] or t.accent)
		root.Visible = true
		card.Position = if motion.enabled() then above else home -- device-check: ignore (slide in)
		motion.tween(card, "open", { Position = home })
		motion.open(card)
		shown.bump()
		sweep.Offset = rbx.Vector2.new(-1, 0)
		motion.tween(sweep, "wipe", { Offset = rbx.Vector2.new(1, 0) })
	end
	-- Fold away, then `done` (at once when gated).
	function api.hide(done: () -> ())
		motion.close(card, function()
			root.Visible = false
			done()
		end)
	end
	return table.freeze(api)
end

return table.freeze(AchievementCard)
