--!strict
-- The loading screen's kites (#1427): a logo kite behind the title, and a hero kite high on
-- the right whose string flutters down to the bottom-left corner. Frames only (no uploaded
-- art); `rbx` is the engine types so the Lune spec builds it.

local LoadingKite = {}

LoadingKite.SEGMENTS = 10 -- string pieces from the hero kite to the corner
LoadingKite.FLUTTER = 0.012 -- the string's sway at its slack end, as a share of the screen
LoadingKite.ANCHOR = { 0.04, 1.02 } -- where the string leaves the screen (scale x, y)
LoadingKite.HERO = { 0.8, 0.2 } -- the hero kite's rest position (scale x, y)

-- The hero kite's sway after `t` seconds: a slow tilt and a small rise and fall.
function LoadingKite.bob(t: number): (number, number)
	return math.sin(t * 1.3) * 6, math.sin(t * 0.9) * 0.012
end

-- The string's points from the kite (1) to the anchor (n + 1), as screen scale. A wave runs
-- down it, swaying more toward the slack end; at `t` 0 with no sway it is a straight line.
function LoadingKite.flutter(t: number, n: number, kite: { number }): { { number } }
	local ax, ay = LoadingKite.ANCHOR[1], LoadingKite.ANCHOR[2]
	local points = {}
	for i = 0, n do
		local f = i / n
		local sway = math.sin(t * 4 - f * 6) * LoadingKite.FLUTTER * math.sin(f * math.pi)
		table.insert(points, { kite[1] + (ax - kite[1]) * f + sway, kite[2] + (ay - kite[2]) * f })
	end
	return points
end

-- A diamond kite: a rotated paper square with an ink outline and its two spars.
local function diamond(rbx: any, name: string, px: number, fill: any, ink: any): any
	local kite = rbx.Instance.new("Frame")
	kite.Name = name
	kite.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
	kite.Size = rbx.UDim2.fromOffset(px, px)
	kite.Rotation = 45
	kite.BackgroundColor3 = fill
	kite.BorderSizePixel = 0
	local stroke = rbx.Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = ink, 3
	stroke.Parent = kite
	for _, spar in { { 1, 0.04 }, { 0.04, 1 } } do
		local bar = rbx.Instance.new("Frame")
		bar.Name = "Spar"
		bar.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		bar.Position = rbx.UDim2.fromScale(0.5, 0.5)
		bar.Size = rbx.UDim2.fromScale(spar[1], spar[2])
		bar.BackgroundColor3, bar.BackgroundTransparency, bar.BorderSizePixel = ink, 0.5, 0
		bar.Parent = kite
	end
	return kite
end

-- The logo kite goes behind the card's title; the hero kite and its string onto `screen`.
function LoadingKite.build(rbx: any, screen: any, title: any, colours: any): any
	local logo = diamond(rbx, "LogoKite", 64, colours.accent, colours.outline)
	logo.Position = rbx.UDim2.new(0.5, 0, 0, 34) -- above the title, never on it
	logo.Size = rbx.UDim2.fromOffset(44, 44)
	logo.ZIndex = title.ZIndex - 1
	logo.Parent = title.Parent
	local hero = diamond(rbx, "HeroKite", 72, colours.accent, colours.outline)
	hero.Position = rbx.UDim2.fromScale(LoadingKite.HERO[1], LoadingKite.HERO[2])
	hero.Parent = screen
	local pieces = {}
	for i = 1, LoadingKite.SEGMENTS do
		local piece = rbx.Instance.new("Frame")
		piece.Name = `String{i}`
		piece.AnchorPoint = rbx.Vector2.new(0.5, 0.5)
		piece.BackgroundColor3, piece.BorderSizePixel = colours.outline, 0
		piece.Parent = screen
		pieces[i] = piece
	end
	return { logo = logo, hero = hero, pieces = pieces }
end

-- Lays each string piece between its two points; `size` is the screen's size in pixels.
function LoadingKite.lay(rbx: any, pieces: { any }, points: { { number } }, size: any)
	for i, piece in pieces do
		local a, b = points[i], points[i + 1]
		local dx, dy = (b[1] - a[1]) * size.X, (b[2] - a[2]) * size.Y
		piece.Position = rbx.UDim2.fromScale((a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
		piece.Size = rbx.UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, 2)
		piece.Rotation = math.deg(math.atan2(dy, dx))
	end
end

return LoadingKite
