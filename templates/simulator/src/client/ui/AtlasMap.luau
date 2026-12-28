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

-- The string's sideways position for level n as a 0-1 fraction of the canvas width: two
-- detuned sines, so the path meanders without ever repeating or forming a ring.
local function curve(n: number): number
	return math.clamp(0.5 + 0.24 * math.sin(n * 0.83) + 0.1 * math.sin(n * 2.31), 0.12, 0.88)
end

function AtlasMap.mount(d: any)
	local rbx = d.rbx
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local hex, s = rbx.Color3.fromHex, UDim2.fromScale
	local tokens = d.tokens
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

	-- The string itself: pooled 4px ink connectors between consecutive node centres.
	-- A node: a paper chip on an ink rim carrying the level number.
	local links = {} :: { any }
	for i = 1, 2 * AtlasMap.SPAN do
		links[i] = new("Frame", {
			Name = `Link{i}`,
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
			Size = rbx.UDim2.fromOffset(0, 4), -- device-check: ignore (canvas px, stretched per link)
			BackgroundColor3 = hex(tokens.ink),
			BorderSizePixel = 0,
		}, scroll)
	end

	local nodes = {} :: { any }
	for i = 1, 2 * AtlasMap.SPAN + 1 do
		local b = new("TextButton", {
			Name = `Node{i}`,
			Size = rbx.UDim2.fromOffset(AtlasMap.NODE, AtlasMap.NODE), -- device-check: ignore (44+ px tap target)
			AnchorPoint = rbx.Vector2.new(0.5, 0.5),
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
		nodes[i] = b
	end

	local at, pick = 1, nil :: any -- part 2 reads v.stars into the nodes
	local centre = 1 -- the level the scroll sits on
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
		return curve(n) * w, AtlasMap.CANVAS - (n - 1) * AtlasMap.GAP
	end
	-- Refit the pools to the levels around `centre`: links connect node i to node i+1.
	local function paint()
		for i, b in nodes do
			local n = centre - AtlasMap.SPAN - 1 + i
			local x, y = spot(n)
			b.Name, b.Position = `Lv{n}`, rbx.UDim2.fromOffset(x, y) -- device-check: ignore (canvas px)
			b.Num.Text = tostring(n)
			b.Active = n <= at -- locked levels past `at` never pick
			b.Num.TextTransparency = if n > at then 0.5 else 0
		end
		for i, l in links do
			local n = centre - AtlasMap.SPAN - 1 + i
			local x1, y1 = spot(n)
			local x2, y2 = spot(n + 1)
			l.Visible = n >= 1
			l.Position = rbx.UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2) -- device-check: ignore (canvas px)
			l.Size = rbx.UDim2.fromOffset(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2), 4) -- device-check: ignore (canvas px, a 4 px string link)
			l.Rotation = math.deg(math.atan2(y2 - y1, x2 - x1))
		end
	end
	local function scrollTo(n: number)
		centre = math.max(1, n)
		paint()
		local _, y = spot(centre)
		local _, vh = view()
		-- 60% down the viewport: the climb reads ahead of the player, not behind.
		scroll.CanvasPosition = rbx.Vector2.new(0, math.max(0, y - vh * 0.6))
	end
	pcall(function() -- Studio scrolls by touch; the spec drives scrollTo directly
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			local y = scroll.CanvasPosition.Y
			local _, vh = view()
			scrollTo((AtlasMap.CANVAS - y - vh * 0.6) / AtlasMap.GAP + 1)
		end)
	end)
	local api = { root = root, scroll = scroll }
	function api.set(v: { at: number, stars: { [number]: number }? })
		at = v.at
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
