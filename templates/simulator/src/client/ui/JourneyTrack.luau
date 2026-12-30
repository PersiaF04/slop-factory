--!strict
-- JourneyTrack (#1756): the journey card's full reward track — a virtualised strip of
-- POOL paper rows over a `total`-node canvas, so a 50-node track costs POOL row frames at
-- most on a low-end phone, and a drag settle snaps the scroll to a row edge. `window`,
-- `topFor`, `centreAt` and `snap` are pure maths the spec drives; nothing at module level
-- touches a game service.
local LeaderRows = require("./LeaderRows")
local JourneyTrack = {}

JourneyTrack.ROW = 52 -- px a node row stands: the 44 px touch floor plus its gap
JourneyTrack.VIEW = 4 -- rows tall in the window
JourneyTrack.POOL = 9 -- rows ever built: the view plus a buffer above and below
JourneyTrack.SETTLE = 0.25 -- s the scroll must sit still before it snaps to a row edge

-- The pool window around the node at the view's centre: [first, last] inside 1..total.
function JourneyTrack.window(centre: number, total: number): (number, number)
	local half = (JourneyTrack.POOL - 1) // 2
	local first =
		math.clamp(math.floor(centre + 0.5) - half, 1, math.max(1, total - JourneyTrack.POOL + 1))
	return first, math.min(total, first + JourneyTrack.POOL - 1)
end

-- The canvas offset (px) with node `k` at the window's top edge.
function JourneyTrack.topFor(k: number): number
	return math.max(0, (k - 1) * JourneyTrack.ROW)
end

-- The node nearest the view's centre for a canvas offset.
function JourneyTrack.centreAt(top: number, viewH: number): number
	return math.max(1, math.floor((top + viewH / 2) / JourneyTrack.ROW) + 1)
end

-- The canvas offset a settle snaps to: the nearest row edge.
function JourneyTrack.snap(top: number): number
	return math.max(0, math.floor(top / JourneyTrack.ROW + 0.5)) * JourneyTrack.ROW
end

-- `env` carries rbx/theme/motion like every client module; `d.fmt(k)` gives the row's
-- line (the caller owns the string table), `d.settle`'s delay falls back to task.delay.
function JourneyTrack.new(
	env: any,
	d: {
		parent: any,
		order: number,
		total: number,
		theme: any, -- shared/Theme: LeaderRows.kit tokens (base, font, size, radius, stroke)
		title: string?,
		fmt: (k: number) -> string,
		phone: boolean?,
		delay: ((number, () -> ()) -> ())?,
	}
)
	local rbx, tk, UDim2, Vector2 = env.rbx, d.theme, env.rbx.UDim2, env.rbx.Vector2
	local kit = LeaderRows.kit(env, tk, d.phone)
	local make, text, hex = kit.make, kit.text, kit.hex
	local ROW, head = JourneyTrack.ROW, if d.title then 26 else 0
	local host = make("Frame", {
		Name = "JourneyTrack",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, head + JourneyTrack.VIEW * ROW),
		LayoutOrder = d.order,
	}, d.parent)
	make("UIListLayout", { SortOrder = rbx.Enum.SortOrder.LayoutOrder }, host)
	if d.title then
		text("TextLabel", "label", host, {
			Name = "Title",
			Text = d.title,
			Size = UDim2.new(1, 0, 0, head),
			TextXAlignment = rbx.Enum.TextXAlignment.Left,
			LayoutOrder = 1,
		})
	end
	local scroll = make("ScrollingFrame", {
		Name = "Track",
		Size = UDim2.new(1, 0, 0, JourneyTrack.VIEW * ROW),
		AutomaticCanvasSize = rbx.Enum.AutomaticSize.None,
		CanvasSize = UDim2.new(1, 0, 0, d.total * ROW), -- full width, `total` rows of px height
		ScrollingDirection = rbx.Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = hex("kraft"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, host)
	local pool = {}
	for i = 1, JourneyTrack.POOL do
		local f = make("Frame", {
			Name = `Row{i}`,
			Visible = false,
			Size = UDim2.new(1, -8, 0, ROW - 8),
			BackgroundColor3 = hex("paper"),
		}, scroll)
		make("UICorner", { CornerRadius = rbx.UDim.new(0, tk.radius.small) }, f)
		pool[i] = {
			frame = f,
			edge = make("UIStroke", { Thickness = tk.stroke.hairline, Color = hex("kraft") }, f),
			line = text("TextLabel", "label", f, {
				Size = UDim2.new(1, -16, 1, 0),
				Position = UDim2.fromOffset(8, 0), -- device-check: ignore (inside a row chip)
				TextXAlignment = rbx.Enum.TextXAlignment.Left,
			}),
			k = 0,
		}
	end
	local next_: number?, settled = 1, 0
	-- The viewport's px height; ScrollingFrame.AbsoluteSize only exists in a real place.
	local function viewH(): number
		local ok, size = pcall(function(): any
			return scroll.AbsoluteSize.Y
		end)
		return if ok and size then size else JourneyTrack.VIEW * ROW
	end
	local function paint()
		local y = scroll.CanvasPosition.Y
		local first, last = JourneyTrack.window(JourneyTrack.centreAt(y, viewH()), d.total)
		for i, slot in pool do
			local k = first + i - 1
			slot.frame.Visible = k <= last
			if k <= last then
				if slot.k ~= k then -- a reused strip gets its new node
					slot.k = k
					slot.frame.Position = UDim2.fromOffset(4, JourneyTrack.topFor(k) + 4) -- device-check: ignore (canvas px)
					slot.line.Text = d.fmt(k)
				end
				local got = next_ == nil or k < next_
				slot.frame.BackgroundColor3 = hex(if got then "kraft" else "paper")
				slot.line.TextTransparency = if got then 0.4 elseif k == next_ then 0 else 0.25
				slot.edge.Color = hex(if k == next_ then "accent" else "kraft")
			end
		end
	end
	local function snap()
		local y, s = scroll.CanvasPosition.Y, JourneyTrack.snap(scroll.CanvasPosition.Y)
		if s ~= y then
			if env.motion then
				env.motion.tween(scroll, "sheet", { CanvasPosition = Vector2.new(0, s) })
			else
				scroll.CanvasPosition = Vector2.new(0, s)
			end
		end
	end
	-- Wrapped so the type is one function, not a union with task.delay's thread-returning overloads.
	local delay: ((number, () -> ()) -> ())? = d.delay
		or (
			if task
				then function(t: number, f: () -> ())
					task.delay(t, f)
				end
				else nil
		)
	-- What the CanvasPosition signal does; the spec calls it directly like AtlasMap's.
	local function sync()
		paint()
		settled += 1
		local mine = settled
		if delay then
			delay(JourneyTrack.SETTLE, function()
				if mine == settled then
					snap()
				end
			end)
		else
			snap()
		end
	end
	pcall(function()
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(sync)
	end)
	local api = { root = host, scroll = scroll, sync = sync }
	function api.set(next: number?)
		next_ = next
		paint()
	end
	function api.scrollTo(k: number)
		scroll.CanvasPosition = Vector2.new(0, JourneyTrack.topFor(k))
		paint()
	end
	function api.live(): number -- GuiObjects the window holds: the instance-count budget
		local n = 0
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then
				n += 1
			end
		end
		return n
	end
	paint()
	return api
end

return table.freeze(JourneyTrack)
