--!strict
-- RouteString (#1205, part of #1175): the zone bar's kite string (rules in shared/ZoneRoute).
-- Paper dots mark the route, an inked string fills it in a clip, diamond ticks split it into
-- segments and pop (Back.Out) as the fill passes them, and a paper kite with a two-bow tail
-- flies at the fill's head. Built once with no per-frame instances and no connections.
-- `show` places the fill and `hover` lifts and tilts the kite. Static under gated motion.
--
--   local string_ = RouteString.new(env, { theme = Theme, rules = ZoneRoute })
--   string_.root.Parent = card; string_.show(0.4); string_.hover(-0.1, 6)
local RouteString = {}

RouteString.DOTS = 14 -- dot gaps along the route

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum
	motion: any, -- env.motion: scale
}

function RouteString.new(env: Env, o: { theme: any, rules: any })
	local rbx, Theme, rules = env.rbx, o.theme, o.rules
	local UDim2, Vector2, t = rbx.UDim2, rbx.Vector2, Theme.base
	local square = rbx.Enum.SizeConstraint.RelativeYY
	local function cut(parent: any, name: string, tone: string, round: boolean?): any
		local f = rbx.Instance.new("Frame")
		f.Name, f.BorderSizePixel, f.AnchorPoint = name, 0, Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = rbx.Color3.fromHex(t[tone])
		local corner = rbx.Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = rbx.UDim.new(if round then 1 else 0.2, 0), f
		f.Parent = parent
		return f
	end
	local function seam(f: any)
		local s = rbx.Instance.new("UIStroke")
		s.Color, s.Thickness, s.Parent = rbx.Color3.fromHex(t.ink), Theme.stroke.hairline, f
	end
	local function at(f: any, x: number, y: number)
		f.Position = UDim2.fromScale(x, y) -- device-check: ignore (a spot on the string)
	end

	local root = cut(nil, "RouteString", "ink", true)
	root.BackgroundTransparency = 1
	for i = 0, RouteString.DOTS do
		local dot = cut(root, `Dot{i}`, "paper", true)
		dot.Size, dot.SizeConstraint = UDim2.fromScale(0.22, 0.22), square
		at(dot, i / RouteString.DOTS, 0.5)
	end
	local clip = rbx.Instance.new("Frame")
	clip.Name, clip.BackgroundTransparency, clip.ClipsDescendants = "Clip", 1, true
	clip.Parent = root
	local inked = cut(clip, "Inked", "premium", true)
	inked.AnchorPoint = Vector2.new(0, 0.5)
	at(inked, 0, 0.5)
	seam(inked)
	local ticks = {}
	for i = 1, rules.SEGMENTS - 1 do
		local tick = cut(root, `Tick{i}`, "paper")
		tick.Size, tick.SizeConstraint = UDim2.fromScale(0.5, 0.5), square
		tick.Rotation, tick.ZIndex = 45, 2
		seam(tick)
		at(tick, rules.tick(i), 0.5)
		ticks[i] = tick
	end
	-- The kite: a diamond, its red top sail and a two-bow tail hanging from its foot.
	local kite = cut(root, "Kite", "accent")
	kite.Size, kite.SizeConstraint, kite.ZIndex = UDim2.fromScale(1.15, 1.15), square, 4
	seam(kite)
	local sail = cut(kite, "Sail", "close")
	sail.Size, sail.ZIndex = UDim2.fromScale(0.5, 0.5), 5
	at(sail, 0.25, 0.25)
	for i, tone in { "paper", "premium" } do
		local bow = cut(kite, `Bow{i}`, tone, true)
		bow.Size, bow.ZIndex, bow.Rotation = UDim2.fromScale(0.3, 0.16), 3, -45
		at(bow, 1 + 0.2 * i, 1 + 0.2 * i)
		seam(bow)
	end

	local route = { root = root, kite = kite }
	local shown, lift, tilt = 0, 0, 0
	local function place()
		at(kite, shown, 0.5 + lift)
		kite.Rotation = 45 + tilt -- a diamond: the square stood on its point
	end
	-- Fill the string to `progress` (0..1); ticks light and pop as the fill passes them.
	function route.show(progress: number)
		local was = shown
		shown = math.clamp(progress, 0, 1)
		clip.Size = UDim2.fromScale(shown, 1)
		inked.Size = UDim2.fromScale(1 / math.max(shown, 0.01), 0.24) -- spans the whole string
		for i, tick in ticks do
			tick.BackgroundColor3 =
				rbx.Color3.fromHex(t[if rules.reached(i, shown) then "premium" else "paper"])
		end
		for _, i in rules.crossed(was, shown) do
			if ticks[i] then
				env.motion.scale(ticks[i], "pulse")
			end
		end
		place()
	end
	-- Lift the kite (a share of the string's height, up is negative) and tilt it (degrees).
	function route.hover(up: number, degrees: number)
		lift, tilt = up, degrees
		place()
	end
	route.show(0)
	return route
end

return table.freeze(RouteString)
