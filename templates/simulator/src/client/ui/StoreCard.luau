--!strict
-- StoreCard (#1184): a Robux store card: its PaperIcon emblem, name, benefit and term lines,
-- a Robux price button (motion.press) and a gold Owned badge. Theme tokens, fixed TextSizes
-- (no TextScaled) and a fixed row height for the card's ScrollingFrame.
--   local card = StoreCard.row(env, entry, emblem)   -- { frame, buy, badge, set(owned) }

local PaperIcon = require("./PaperIcon")

local StoreCard = {}

StoreCard.ROW = 104 -- px card height at UIScale 1
StoreCard.HERO = 148 -- px hero banner height
StoreCard.HEADING = 40 -- px shelf heading height
StoreCard.HERO_FADE = 0.2 -- how far the hero sheet eases from skyDeep toward sky

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Enum/Font
	theme: any, -- ReplicatedStorage.Simulator.Theme
	motion: any, -- env.motion (press, scale)
	store: any, -- ReplicatedStorage.Simulator.Store (TEXT, priceText)
	tokens: any?,
	phone: boolean?,
}

local function kit(env: Env)
	local rbx, Theme = env.rbx, env.theme
	local tokens = env.tokens or Theme.base
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local k = { rbx = rbx, UDim2 = UDim2, tokens = tokens }
	function k.make(class: string, props: { [string]: any }, parent: any?): any
		local o = rbx.Instance.new(class)
		for key, v in props do
			o[key] = v
		end
		o.Parent = parent
		return o
	end
	function k.skin(o: any, fill: string, radius: number, stroke: number?)
		o.BackgroundColor3, o.BorderSizePixel = rbx.Color3.fromHex(tokens[fill]), 0
		k.make("UICorner", { CornerRadius = rbx.UDim.new(0, radius) }, o)
		if stroke then
			k.make("UIStroke", {
				Color = rbx.Color3.fromHex(tokens.ink),
				Thickness = stroke,
				ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border,
			}, o)
		end
	end
	function k.text(parent: any, role: string, surface: string, text: string, h: number): any
		return k.make("TextLabel", {
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			FontFace = Theme.font(role, rbx.Font, rbx.Enum),
			TextSize = Theme.size(role, env.phone),
			TextColor3 = rbx.Color3.fromHex(Theme.textOn(tokens, surface)),
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			TextTruncate = rbx.Enum.TextTruncate.AtEnd,
			TextWrapped = true,
			Text = text,
		}, parent)
	end
	return k
end

-- The card body (rows and the hero): emblem left, text column, price button right.
local function body(
	env: Env,
	e: any,
	emblem: any,
	surface: string,
	height: number,
	art: number
): any
	local k, Theme = kit(env), env.theme
	local UDim2 = k.UDim2
	local frame = k.make("Frame", { Name = `Store_{e.key}`, Size = UDim2.new(1, 0, 0, height) })
	k.skin(frame, surface, Theme.radius.large, Theme.stroke.regular)
	local icon = PaperIcon.new({ rbx = env.rbx, theme = Theme, tokens = k.tokens }, emblem)
	icon.AnchorPoint, icon.Size = env.rbx.Vector2.new(0, 0.5), UDim2.fromScale(art, art)
	icon.SizeConstraint = env.rbx.Enum.SizeConstraint.RelativeYY
	icon.Position = UDim2.new(0, 12, 0.5, 0) -- device-check: ignore (inside a slot-placed card)
	icon.Parent = frame
	local inset = math.floor(height * art) + 24
	local column = k.make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, inset, 0, 10), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.68, -inset, 1, -20),
	}, frame)
	k.make("UIListLayout", { SortOrder = env.rbx.Enum.SortOrder.LayoutOrder }, column)
	local buy = k.make("TextButton", {
		Name = "Buy",
		AnchorPoint = env.rbx.Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		Size = UDim2.new(0.3, -16, 0, 52),
		AutoButtonColor = false,
		FontFace = Theme.font("label", env.rbx.Font, env.rbx.Enum),
		TextSize = Theme.size("label", env.phone),
		Text = "",
	}, frame)
	k.make("UISizeConstraint", { MaxSize = env.rbx.Vector2.new(160, 52) }, buy)
	k.skin(buy, "buy", Theme.radius.small, Theme.stroke.regular)
	-- The price chip's Robux icon placeholder (#1756): a tilted gold token drawn from a
	-- frame — no real asset — and padding so the text clears it.
	local robux = k.make("Frame", {
		Name = "RobuxIcon",
		AnchorPoint = env.rbx.Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0), -- device-check: ignore (inside the price chip)
		Size = UDim2.fromOffset(20, 20), -- device-check: ignore (an icon, not a touch target)
		Rotation = 45,
		BackgroundColor3 = env.rbx.Color3.fromHex(k.tokens.premium),
		BorderSizePixel = 0,
	}, buy)
	k.make("UICorner", { CornerRadius = env.rbx.UDim.new(0, 5) }, robux)
	k.make("UIStroke", {
		Color = env.rbx.Color3.fromHex(k.tokens.ink),
		Thickness = Theme.stroke.hairline,
	}, robux)
	k.make("UIPadding", { PaddingLeft = env.rbx.UDim.new(0, 36) }, buy)
	env.motion.press(buy)
	local badge = k.text(frame, "label", "premium", env.store.TEXT.owned, 26)
	badge.Name, badge.Visible, badge.ZIndex, badge.Rotation = "Owned", false, 5, 6
	badge.AnchorPoint, badge.Size = env.rbx.Vector2.new(0.5, 0.5), UDim2.new(0.2, 0, 0, 26)
	badge.Position = UDim2.new(1, -40, 0, 18) -- device-check: ignore (inside a slot-placed card)
	badge.TextXAlignment, badge.BackgroundTransparency = env.rbx.Enum.TextXAlignment.Center, 0
	k.skin(badge, "premium", Theme.radius.small, Theme.stroke.regular)

	local card = { frame = frame, buy = buy, badge = badge, column = column, kit = k }
	-- Owned passes wear the badge and a gold Owned button; pending items read Soon on kraft.
	function card.set(owned: boolean?)
		local was = badge.Visible
		local fill = if e.kind == "pass" and owned
			then "premium"
			elseif e.live then "buy"
			else "kraft"
		buy.Text = env.store.priceText(e, owned)
		robux.Visible = e.live and not (e.kind == "pass" and owned == true) -- only next to a price
		buy.BackgroundColor3 = env.rbx.Color3.fromHex(k.tokens[fill])
		buy.TextColor3 = env.rbx.Color3.fromHex(Theme.textOn(k.tokens, fill))
		badge.Visible = e.kind == "pass" and owned == true
		if badge.Visible and not was then
			env.motion.scale(badge, "pulse")
		end
	end
	card.set(false)
	return card
end

function StoreCard.row(env: Env, e: any, emblem: any): any
	local card = body(env, e, emblem, "paper", StoreCard.ROW, 0.78)
	local k = card.kit
	k.text(card.column, "label", "paper", e.name, 24).LayoutOrder = 1
	k.text(card.column, "body", "paper", e.line, 36).LayoutOrder = 2
	local term = k.text(card.column, "body", "paper", e.term, 20)
	term.LayoutOrder, term.TextTransparency = 3, 0.35
	return card
end

-- A shelf's title on a strip of kraft tape.
function StoreCard.heading(env: Env, title: string): any
	local k = kit(env)
	local h = k.text(nil, "heading", "kraft", title, StoreCard.HEADING)
	local UDim2 = k.UDim2
	h.Size = UDim2.new(0.6, 0, 0, StoreCard.HEADING)
	h.BackgroundTransparency, h.Rotation = 0, -1
	k.skin(h, "kraft", env.theme.radius.small)
	k.make("UIPadding", { PaddingLeft = env.rbx.UDim.new(0, 12) }, h)
	return h
end

-- The "Best Value" ribbon (#1756), pinned to a pack card's top-right corner: the spot the
-- Owned badge takes on passes, which packs never show. Pure decoration; Store.bestValue
-- picks the card and StorePage pins it.
function StoreCard.ribbon(env: Env, frame: any): any
	local k = kit(env)
	local UDim2 = k.UDim2
	local tag = k.text(frame, "label", "premium", env.store.TEXT.bestValue, 24)
	tag.Name, tag.ZIndex, tag.Rotation = "BestValue", 6, -6
	tag.AnchorPoint, tag.Size = env.rbx.Vector2.new(1, 0.5), UDim2.new(0.34, 0, 0, 24)
	tag.Position = UDim2.new(1, -8, 0, 14) -- device-check: ignore (a corner ribbon on its card)
	tag.TextXAlignment, tag.BackgroundTransparency = env.rbx.Enum.TextXAlignment.Center, 0
	k.skin(tag, "premium", env.theme.radius.small, env.theme.stroke.hairline)
	return tag
end

-- The hero banner: the featured pass on a deep-sky sheet fading to sky, with its ribbon.
function StoreCard.hero(env: Env, e: any, emblem: any): any
	-- A smaller emblem keeps the text column wide enough for the name on a 390 px phone.
	local card = body(env, e, emblem, "skyDeep", StoreCard.HERO, 0.6)
	local k, rbx = card.kit, env.rbx
	-- UIGradient multiplies the fill, so the sheet goes white and the gradient carries the
	-- colour: deep sky easing a little lighter toward the buy button, chalk text still >= 4.5:1.
	card.frame.BackgroundColor3 = rbx.Color3.fromHex(k.tokens.chalk)
	local light = env.theme.mix(k.tokens.skyDeep, k.tokens.sky, StoreCard.HERO_FADE)
	k.make("UIGradient", {
		Color = rbx.ColorSequence.new(
			rbx.Color3.fromHex(k.tokens.skyDeep),
			rbx.Color3.fromHex(light)
		),
	}, card.frame)
	local ribbon = k.text(card.column, "label", "premium", env.store.TEXT.featured, 26)
	local UDim2 = k.UDim2
	ribbon.Size, ribbon.Rotation = UDim2.new(0.5, 0, 0, 26), -3
	ribbon.BackgroundTransparency, ribbon.TextXAlignment = 0, rbx.Enum.TextXAlignment.Center
	k.skin(ribbon, "premium", env.theme.radius.small, env.theme.stroke.regular)
	local name = k.text(card.column, "heading", "skyDeep", e.name, 40)
	name.LayoutOrder = 2
	k.make(
		"UIStroke",
		{ Color = rbx.Color3.fromHex(k.tokens.ink), Thickness = env.theme.stroke.regular },
		name
	)
	k.text(card.column, "body", "skyDeep", e.line, 22).LayoutOrder = 3
	k.text(card.column, "body", "skyDeep", e.term, 20).LayoutOrder = 4
	return card
end

return table.freeze(StoreCard)
