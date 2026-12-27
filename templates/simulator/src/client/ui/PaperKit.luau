--!strict
-- PaperKit (#1180): the paper-craft builders the quest notice board shares (ui/QuestNote,
-- ui/QuestBoard), all on Theme tokens: rounded and outlined boxes, fixed-size labels, ink
-- outlines, in-card placement, and the drawn reward glyphs (no emoji, no image assets).
--
--   local k = PaperKit.new({ rbx = rbx, theme = Theme, phone = phone, tokens = look? })
--   local slip = k.box(parent, Theme.base.paper, Theme.radius.small, Theme.stroke.regular)
--   local glyphs = k.glyphs(holder); glyphs.coin.Visible = true
local PaperKit = {}

function PaperKit.new(deps: any)
	local r, T = deps.rbx, deps.theme
	local UDim2, K = r.UDim2, deps.tokens or T.base -- tokens: an event's derived theme
	local k = { tokens = K }
	function k.hex(token: string): any
		return r.Color3.fromHex(token)
	end
	function k.corner(gui: any, radius: number) -- a negative radius rounds fully
		local c = r.Instance.new("UICorner")
		c.CornerRadius = if radius < 0 then r.UDim.new(1, 0) else r.UDim.new(0, radius)
		c.Parent = gui
	end
	function k.box(parent: any, colour: string?, radius: number?, weight: number?): any
		local f = r.Instance.new("Frame")
		f.BorderSizePixel, f.BackgroundTransparency = 0, if colour then 0 else 1
		f.BackgroundColor3 = k.hex(colour or K.paper)
		if radius then
			k.corner(f, radius)
		end
		if weight then
			local s = r.Instance.new("UIStroke")
			s.Thickness, s.Color, s.Parent = weight, k.hex(K.ink), f
		end
		f.Parent = parent
		return f
	end
	function k.label(parent: any, role: string, colour: string, class: string?): any
		local l = r.Instance.new(class or "TextLabel")
		l.BackgroundTransparency, l.TextColor3 = 1, k.hex(colour)
		l.FontFace, l.TextSize = T.font(role, r.Font, r.Enum), T.size(role, deps.phone)
		l.Parent = parent
		return l
	end
	function k.outline(gui: any, weight: number?)
		local s = r.Instance.new("UIStroke")
		s.ApplyStrokeMode = r.Enum.ApplyStrokeMode.Contextual
		s.Thickness, s.Color, s.Parent = weight or T.stroke.regular, k.hex(K.ink), gui
	end
	-- Every in-card position goes through here: the card itself is slot-placed (Slots.panel).
	function k.at(gui: any, ax: number, ay: number, xs: number, xo: number, ys: number, yo: number)
		gui.AnchorPoint = r.Vector2.new(ax, ay)
		gui.Position = UDim2.new(xs, xo, ys, yo) -- device-check: ignore (inside the slot-placed card)
	end
	function k.square(gui: any, scale: number, x: number, y: number)
		k.at(gui, 0.5, 0.5, x, 0, y, 0)
		gui.SizeConstraint = r.Enum.SizeConstraint.RelativeYY -- square, from the height
		gui.Size = UDim2.fromScale(scale, scale)
	end
	-- One drawn glyph per QuestBoard.ICONS kind, centred in `holder`; show one at a time.
	function k.glyphs(holder: any): { [string]: any }
		local glyphs: { [string]: any } = {}
		-- Coin: a gold disc with a struck diamond. Gem: a sky diamond with a shine facet. Boost: a
		-- deep-sky disc with a chalk chevron (a diamond whose lower half a cutter hides).
		local LOOK: { [string]: { any } } = {
			coin = { K.premium, T.mix(K.premium, K.kraft, 0.35), 1, 0.5 },
			gem = { K.sky, K.chalk, 0.74, 0.36 },
			boost = { K.skyDeep, K.chalk, 1, 0.5 },
		}
		for icon, look in LOOK do
			local gem = icon == "gem"
			local disc = k.box(holder, look[1], if gem then T.radius.small else -1, T.stroke.bold)
			k.square(disc, look[3], 0.5, 0.5)
			local inner = k.box(
				disc,
				look[2],
				T.radius.small,
				if icon == "coin" then T.stroke.hairline else nil
			)
			k.square(
				inner,
				if gem then 0.4 else 0.5,
				look[4],
				if icon == "boost" then 0.62 else look[4]
			)
			disc.Rotation, inner.Rotation = if gem then 45 else 0, if gem then 0 else 45
			inner.BackgroundTransparency = if gem then 0.35 else 0
			if icon == "boost" then
				k.square(k.box(inner, K.skyDeep), 1, 0.82, 0.82)
			end
			disc.Name, glyphs[icon] = icon, disc
		end
		return glyphs
	end
	return k
end

return table.freeze(PaperKit)
