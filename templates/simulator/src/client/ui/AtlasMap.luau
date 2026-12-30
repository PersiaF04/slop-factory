--!strict
-- AtlasMap (#1790 E4): the endless Sky Atlas map. One kite string winds upward; a node per
-- level shows its number and stars, locked levels past `at` dim behind a padlock. Nodes are
-- virtualised: a pool of 2*SPAN+1 nodes covers the levels within SPAN of the scroll centre
-- and rebuilds on scroll, so level 2,000 scrolls as smoothly as level 2. Pure render; the
-- Atlas contract supplies each level, taps fire the caller's pick intent.
local AtlasMap = {}

AtlasMap.SPAN = 30 -- nodes exist for ±SPAN of the scroll centre
AtlasMap.GAP = 64 -- px between levels on the string (nodes are 44+ tap targets)
AtlasMap.NODE = 48 -- the node chip's px size
AtlasMap.CANVAS = 40 * 1000000 -- one endless-feeling canvas: level 625,000 before it runs out
AtlasMap.WIDTH = 300 -- px of canvas the string winds across, centred
AtlasMap.GOLD, AtlasMap.CLOUD, AtlasMap.STORM, AtlasMap.BOSS =
	"premium", "paper", "skyDeep", "premium" -- Theme token names, resolved in mount
-- Episode band tints: token names, each washed WASH of the way to paper so the sky stays light.
AtlasMap.TINTS = table.freeze({ "sky", "buy", "premium", "kraft", "close", "skyDeep" })
AtlasMap.WASH = 0.6

AtlasMap.TEXT = table.freeze({
	star = "★",
	episode = "Episode %d",
	zoomIn = "+",
	zoomOut = "-",
	you = "You",
	away = "Clear +%d", -- a locked level's chip: this many clears still to go
})
AtlasMap.ZOOM = table.freeze({ lo = 0.7, hi = 1.8, step = 1.3 }) -- the ± buttons' range/step
AtlasMap.CHEST_STEP, AtlasMap.BANNER = 20, table.freeze({ fade = 0.14, hold = 1.6 })

-- The string's sideways position for level n as a 0-1 fraction of the canvas width: two
-- detuned sines, so the path meanders without ever repeating or forming a ring.
local function curve(n: number): number
	return math.clamp(0.5 + 0.24 * math.sin(n * 0.83) + 0.1 * math.sin(n * 2.31), 0.12, 0.88)
end
AtlasMap.curve = curve
function AtlasMap.bannerAlpha(t: number): number
	local f, h = AtlasMap.BANNER.fade, AtlasMap.BANNER.hold
	return math.clamp(math.min(t, 2 * f + h - t) / f, 0, 1)
end
function AtlasMap.chestAt(n: number): number?
	local k = if n >= 1 then (3 * n) // AtlasMap.CHEST_STEP else 0
	return if k > (3 * (n - 1)) // AtlasMap.CHEST_STEP then k * AtlasMap.CHEST_STEP else nil
end
function AtlasMap.kiteAt(level: number, width: number, gap: number?): (number, number)
	return curve(level) * width,
		AtlasMap.CANVAS - (level - 1) * (gap or AtlasMap.GAP) - AtlasMap.NODE
end

-- The ± buttons' next zoom factor, clamped to ZOOM's range; `dir` is +1 or -1.
function AtlasMap.zoomStep(zoom: number, dir: number): number
	return math.clamp(
		zoom * AtlasMap.ZOOM.step ^ math.sign(dir),
		AtlasMap.ZOOM.lo,
		AtlasMap.ZOOM.hi
	)
end

function AtlasMap.mount(d: any)
	local rbx = d.rbx
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local hex, s = rbx.Color3.fromHex, UDim2.fromScale
	local tokens, Atlas = d.tokens, d.Atlas
	local function col(key: string) -- a Theme token name, or a hex passthrough
		return hex(tokens[key] or key)
	end
	local function tint(key: string) -- a band tint: the token washed toward paper
		return if d.Theme
			then hex(d.Theme.mix(tokens[key], tokens.paper, AtlasMap.WASH))
			else col(key)
	end
	local Panel = require("./MinigamesPanel") -- its ICONS table maps a minigame id to Icons.ART
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local tap = d.tap or function(b: any, f: () -> ())
		b.Activated:Connect(f)
	end
	local font = d.Theme and d.Theme.font("heading", rbx.Font, rbx.Enum)

	local root = new("Frame", { Name = "AtlasMap", BackgroundTransparency = 1 }, d.layer)
	if d.Fit and d.slot then
		d.Fit.apply(root, d.slot)
	end
	local scroll = new("ScrollingFrame", {
		Name = "Scroll",
		Size = s(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = rbx.Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(1, 0, 0, AtlasMap.CANVAS), -- full width, an endless px height
		ScrollBarThickness = 4,
	}, root)

	-- Episode bands tint the sky behind the string; ±SPAN never spans more than 5.
	local bands = {} :: { any }
	for i = 1, 5 do
		bands[i] = new("Frame", {
			Name = `Band{i}`,
			Size = UDim2.new(1, 0, 0, 15 * AtlasMap.GAP),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Visible = false,
		}, scroll)
	end

	-- The string itself: pooled 4px ink connectors between consecutive node centres.
	local links = {} :: { any }
	for i = 1, 2 * AtlasMap.SPAN do
		links[i] = new("Frame", {
			Name = `Link{i}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(0, 4), -- device-check: ignore (canvas px, stretched per link)
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
		}, scroll)
	end

	-- A node: a paper chip on an ink rim carrying the level number, a star line under
	-- it and a padlock badge while the level stays ahead of the player's `at`.
	local nodes = {} :: { any }
	for i = 1, 2 * AtlasMap.SPAN + 1 do
		local b = new("TextButton", {
			Name = `Node{i}`,
			Size = UDim2.fromOffset(AtlasMap.NODE, AtlasMap.NODE), -- device-check: ignore (44+ px tap target)
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = hex(tokens.paper),
			Text = "",
			AutoButtonColor = false,
		}, scroll)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, b)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b) -- the touch floor
		local num = new("TextLabel", {
			Name = "Num",
			Size = s(1, 0.6),
			BackgroundTransparency = 1,
			FontFace = font,
			TextScaled = true,
			TextColor3 = hex(tokens.ink),
		}, b)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 20 }, num)
		local starLine = new("TextLabel", {
			Name = "Stars",
			Position = s(0, 0.55),
			Size = s(1, 0.4),
			BackgroundTransparency = 1,
			FontFace = font,
			TextScaled = true,
			TextColor3 = col(AtlasMap.GOLD),
		}, b)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 14 }, starLine)
		-- Kind badges: a bump makes a bonus cloud, an art medallion marks the boss.
		local cloud = new("Frame", {
			Name = "Cloud",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = s(0.28, 0.3), -- device-check: ignore (a bump on the chip)
			Size = s(0.34, 0.34),
			BackgroundColor3 = col(AtlasMap.CLOUD),
			Visible = false,
		}, b)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, cloud)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, cloud)
		local lock = new("Frame", {
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = s(0.8, 0.16), -- device-check: ignore (inside the face, off the string)
			Size = UDim2.fromOffset(16, 12), -- device-check: ignore (the padlock's px size)
			BackgroundColor3 = hex(tokens.ink),
			Visible = false,
		}, b)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, 3) }, lock)
		local shackle = new("Frame", {
			Name = "Shackle",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = s(0.5, 0.05),
			Size = UDim2.fromOffset(8, 10), -- device-check: ignore (the shackle's px size)
			BackgroundTransparency = 1,
		}, lock)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, shackle)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, shackle)
		local cost = new("TextLabel", { -- the unlock chip on a locked silhouette: "Clear +N"
			Name = "Cost",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = s(0.5, 1.15),
			Size = UDim2.fromOffset(64, 20), -- device-check: ignore (the chip's px size)
			FontFace = font,
			TextScaled = true,
			TextColor3 = hex(tokens.ink),
			BackgroundColor3 = hex(tokens.chalk),
			Visible = false,
		}, b)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, 6) }, cost)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, cost)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 16 }, cost)
		nodes[i] = b
	end

	-- The next level wears an accent ring so it never reads as finished.
	local ring = new("Frame", {
		Name = "Next",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(AtlasMap.NODE * 1.35, AtlasMap.NODE * 1.35), -- device-check: ignore (the ring's px)
		BackgroundTransparency = 1,
		Visible = false,
	}, scroll)
	new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, ring)
	new("UIStroke", { Color = hex(tokens.accent), Thickness = 3 }, ring)

	-- The player's kite rides the `at` node.
	local kite = new("Frame", {
		Name = "Kite",
		Size = UDim2.fromOffset(28, 28), -- device-check: ignore (the marker's px size)
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
	}, scroll)
	local diamond = new("Frame", {
		Name = "Diamond",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = s(0.5, 0.5),
		Size = s(0.8, 0.8),
		Rotation = 45,
		BackgroundColor3 = hex(tokens.accent),
	}, kite)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, diamond)
	local you = new("TextLabel", { -- the "you are here" tag under the kite
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = s(0.5, 1.1),
		Size = UDim2.fromOffset(44, 20), -- device-check: ignore (the tag's px size)
		FontFace = font,
		TextScaled = true,
		Text = AtlasMap.TEXT.you,
		TextColor3 = hex(tokens.ink),
		BackgroundColor3 = hex(tokens.paper),
	}, kite)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, 6) }, you)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = 1.5 }, you)
	new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 16 }, you)
	if d.idle then
		d.idle.bob(diamond)
	end

	local function pill(p: any, name: string, r: number, maxT: number, sz: any)
		local t =
			new("TextLabel", { Name = name, Visible = false, TextScaled = true, Size = sz }, p)
		t.AnchorPoint, t.FontFace, t.TextColor3 = Vector2.new(0.5, 0.5), font, hex(tokens.ink)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, r) }, t)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, t)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = maxT }, t)
		return t
	end
	local chests = {} :: { any }
	for i = 1, 5 do
		chests[i] = pill(scroll, `Chest{i}`, 6, 14, UDim2.fromOffset(38, 24)) -- device-check: ignore (chest badge)
	end
	local banner = pill(root, "EpisodeBanner", 10, 20, s(0.5, 0.09))
	banner.AnchorPoint, banner.Position = Vector2.new(0.5, 0), s(0.5, 0.03)
	local function zoomChip(name: string, y: number, label: string): any
		local b = new("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, y), -- device-check: ignore (44 px zoom chip on the map's corner)
			Size = UDim2.fromOffset(44, 44), -- device-check: ignore (the 44 px touch floor)
			FontFace = font,
			TextScaled = true,
			Text = label,
			TextColor3 = hex(tokens.ink),
			BackgroundColor3 = hex(tokens.paper),
			AutoButtonColor = false,
		}, root)
		new("UICorner", { CornerRadius = rbx.UDim.new(1, 0) }, b)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = 2 }, b)
		new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 20 }, b)
		return b
	end
	local zin = zoomChip("ZoomIn", 8, AtlasMap.TEXT.zoomIn)
	local zout = zoomChip("ZoomOut", 56, AtlasMap.TEXT.zoomOut)

	local at, stars, pick = 1, {}, nil :: any
	local centre, zoom, gapPx = 1, 1, AtlasMap.GAP -- the scroll's level and spacing (GAP×zoom)
	local totalStars, kiteLevel, hasSet, shownEp, bannerSeq = 0, 1, false, 0, 0
	local delay: ((number, () -> ()) -> any)? = d.delay or (if task then task.delay else nil)
	-- The viewport's px size; ScrollingFrame.AbsoluteSize only exists in a real place.
	local function view(): (number, number)
		local ok, size = pcall(function(): any
			return scroll.AbsoluteSize
		end)
		if ok and size then
			return size.X, size.Y
		end
		return AtlasMap.WIDTH, 640
	end
	-- Where level n's node centre sits on the canvas: the string climbs from the bottom.
	local function spot(n: number): (number, number)
		local w = view()
		return curve(n) * w, AtlasMap.CANVAS - (n - 1) * gapPx
	end
	local kiteSpring = d.motion
		and d.motion.spring(1, function(lv: number)
			kiteLevel = lv
			kite.Position = UDim2.fromOffset(AtlasMap.kiteAt(lv, (view()), gapPx)) -- device-check: ignore (canvas px)
		end, 0.75, 3)
	local function showBanner(ep: number)
		bannerSeq += 1
		local seq, m, on = bannerSeq, d.motion, d.motion and d.motion.enabled()
		local a = if on then 1 else 0
		banner.Text, banner.Visible = string.format(AtlasMap.TEXT.episode, ep), true
		banner.BackgroundColor3 = tint(AtlasMap.TINTS[(ep - 1) % #AtlasMap.TINTS + 1])
		banner.BackgroundTransparency, banner.TextTransparency = a, a
		if on then
			m.tween(banner, "fade", { BackgroundTransparency = 0, TextTransparency = 0 })
		end
		if delay then
			delay(AtlasMap.BANNER.hold, function()
				if seq == bannerSeq and on then
					m.tween(banner, "fade", { BackgroundTransparency = 1, TextTransparency = 1 })
				elseif seq == bannerSeq then
					banner.Visible = false
				end
			end)
		end
	end
	-- Refit the pools around `centre`: bands take episodes, links connect node i to i+1, nodes levels.
	local function paint()
		local first, last = centre - AtlasMap.SPAN, centre + AtlasMap.SPAN
		local bi = 0
		for e = math.max(1, (first - 1) // 15 + 1), (last - 1) // 15 + 1 do
			bi += 1
			local band = bands[bi]
			local _, y = spot(e * 15)
			band.Visible = true
			band.Position = UDim2.fromOffset(0, y - gapPx / 2) -- device-check: ignore (canvas px)
			band.Size = UDim2.new(1, 0, 0, 15 * gapPx)
			band.BackgroundColor3 = tint(AtlasMap.TINTS[(e - 1) % 6 + 1])
		end
		for i = bi + 1, #bands do
			bands[i].Visible = false
		end
		for i, b in nodes do
			local n = centre - AtlasMap.SPAN - 1 + i
			local lv = Atlas.level(math.max(1, n), d.seed or 1)
			local x, y = spot(n)
			b.Name, b.Position, b.Visible = `Lv{n}`, UDim2.fromOffset(x, y), n >= 1 -- device-check: ignore (canvas px)
			b.Num.Text = tostring(n)
			local k = math.clamp(stars[n] or 0, 0, 3)
			b.Stars.Text = string.rep(AtlasMap.TEXT.star, k)
			local boss = lv.kind == "boss"
			local size = if boss then AtlasMap.NODE * 1.4 else AtlasMap.NODE
			b.Size = UDim2.fromOffset(size, size) -- device-check: ignore (bosses are bigger)
			b.UIStroke.Color =
				col(if n == at then "accent" elseif boss then AtlasMap.GOLD else "ink")
			b.UIStroke.Thickness = if boss or n == at then 3 else 2
			b.BackgroundColor3 = col(
				if lv.kind == "boss"
					then AtlasMap.BOSS
					elseif lv.kind == "bonus" then AtlasMap.CLOUD
					elseif lv.kind == "storm" then AtlasMap.STORM
					else "paper"
			)
			b.Cloud.Visible = lv.kind == "bonus"
			b.Num.TextColor3 = col(if lv.kind == "storm" then AtlasMap.CLOUD else "ink")
			local medal = b:FindFirstChild("Medal")
			if boss and d.icon and not medal then
				medal = d.icon(Panel.ICONS[lv.type] or "shards") -- the Defence medallion
				medal.Name, medal.Parent = "Medal", b
				medal.AnchorPoint = Vector2.new(0.5, 0.5)
				medal.Position, medal.Size = s(0.5, 0.75), s(0.4, 0.4)
			end
			if medal then
				medal.Visible = boss
			end
			local locked = n > at
			b.Lock.Visible, b.Num.TextTransparency = locked, if locked then 0.5 else 0
			b.Active = not locked
			if locked then -- a dark silhouette plus its "Clear +N" cost chip
				b.BackgroundColor3, b.Num.TextTransparency, b.Stars.Visible = col("ink"), 0.8, false
				b.Cost.Text, b.Cost.Visible = string.format(AtlasMap.TEXT.away, n - at), true
			else
				b.Cost.Visible, b.Stars.Visible = false, true
			end
		end
		for i, l in links do
			local n = centre - AtlasMap.SPAN - 1 + i
			local x1, y1 = spot(n)
			local x2, y2 = spot(n + 1)
			l.Visible = n >= 1
			l.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2) -- device-check: ignore (canvas px)
			l.Size = UDim2.fromOffset(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2), 4) -- device-check: ignore (canvas px, a 4 px string link)
			l.Rotation = math.deg(math.atan2(y2 - y1, x2 - x1))
		end
		local ci = 0
		for n = math.max(1, first), last do
			local g = AtlasMap.chestAt(n)
			if g and ci < #chests then
				ci += 1
				local ch, x, y = chests[ci], spot(n)
				local lit, a = totalStars >= g, if totalStars >= g then 0 else 0.5
				ch.Name, ch.Visible = `Chest{g}`, true
				ch.Text, ch.BackgroundTransparency, ch.TextTransparency =
					tostring(g) .. AtlasMap.TEXT.star, a, a
				ch.Position = UDim2.fromOffset(x + (if curve(n) < 0.5 then 40 else -40), y) -- device-check: ignore (canvas px)
				ch.BackgroundColor3 = col(if lit then AtlasMap.GOLD else "kraft")
			end
		end
		for i = ci + 1, #chests do
			chests[i].Visible = false
		end
		local kx, ky = spot(at)
		kite.Position = UDim2.fromOffset(AtlasMap.kiteAt(kiteLevel, (view()), gapPx)) -- device-check: ignore (canvas px)
		kite.Visible = at >= first and at <= last
		ring.Position, ring.Visible = UDim2.fromOffset(kx, ky), kite.Visible -- device-check: ignore (canvas px, around the kite's node)
		local ep = (math.max(1, math.floor(centre)) - 1) // 15 + 1
		if ep ~= shownEp then
			shownEp = ep
			showBanner(ep)
		end
	end
	local function scrollTo(n: number)
		centre = math.max(1, math.floor(n + 0.5)) -- a whole level: Atlas.level asserts integers
		paint()
		local _, y = spot(centre)
		local _, vh = view()
		-- 60% down the viewport: the climb reads ahead of the player, not behind.
		scroll.CanvasPosition = Vector2.new(0, math.max(0, y - vh * 0.6))
	end
	pcall(function() -- Studio scrolls by touch; the spec drives scrollTo directly
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local y = scroll.CanvasPosition.Y
			local _, vh = view()
			scrollTo((AtlasMap.CANVAS - y - vh * 0.6) / gapPx + 1)
		end)
	end)
	local function zoomBy(dir: number) -- ± chips spread or bunch the string around the centre
		local z = AtlasMap.zoomStep(zoom, dir)
		if z ~= zoom then
			zoom, gapPx = z, AtlasMap.GAP * z
			paint()
			scrollTo(centre)
		end
	end
	tap(zin, function()
		zoomBy(1)
	end)
	tap(zout, function()
		zoomBy(-1)
	end)
	local api = { root = root, scroll = scroll }
	function api.set(v: { at: number, stars: { [number]: number }?, totalStars: number? })
		local moved, sum = hasSet and at ~= v.at, 0
		at, stars, hasSet, kiteLevel = v.at, v.stars or {}, true, v.at
		for _, k in stars do
			sum += math.clamp(k :: number, 0, 3)
		end
		totalStars = v.totalStars or sum
		if kiteSpring then
			(if moved then kiteSpring.set else kiteSpring.snap)(at)
		end
		paint()
	end
	api.scrollTo = scrollTo
	function api.onPick(fn: any)
		pick = fn
	end
	for i, b in nodes do
		tap(b, function()
			local n = centre - AtlasMap.SPAN - 1 + i
			if pick and n <= at then
				pick(n)
			end
		end)
	end
	paint()
	return api
end

return table.freeze(AtlasMap)
