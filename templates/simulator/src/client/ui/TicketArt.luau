--!strict
-- Streak timeline art (#1183), Frames on the Theme tokens: seven day circles on a track that
-- fills to today, a white tick per claimed day, the day-7 gift in gold, and a paper-cut flame.
local TicketArt = {}

TicketArt.DISC = 40 -- px: a day's circle
TicketArt.BIG = 50 -- px: day 7's gold circle, with the gift
TicketArt.HEIGHT = 132 -- px: the track, day label to Claim chip

export type Opts = {
	theme: any, -- ReplicatedStorage.Simulator.Theme
	Font: any,
	phone: boolean?, -- Theme's phone type sizes
}

function TicketArt.new(rbx: any, opts: Opts)
	local T, UDim2, UDim, Enum, Vector2 = opts.theme, rbx.UDim2, rbx.UDim, rbx.Enum, rbx.Vector2
	local base = T.base
	local kit = {}
	local function hex(colour: string): any
		return rbx.Color3.fromHex(colour)
	end
	function kit.make(class: string, props: { [string]: any }, parent: any): any
		local node = rbx.Instance.new(class)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end
	local make = kit.make
	-- A Frame `w` x `h` px; filled with `colour`, else see-through.
	function kit.box(name: string, w: number, h: number, colour: string?, parent: any): any
		return make("Frame", {
			Name = name,
			Size = UDim2.fromOffset(w, h), -- device-check: ignore (fixed-size art in a Scale-sized ticket)
			BackgroundColor3 = hex(colour or base.paper),
			BackgroundTransparency = if colour then 0 else 1,
			BorderSizePixel = 0,
		}, parent)
	end
	local box = kit.box
	function kit.list(parent: any, horizontal: boolean?, gap: number?): any
		return make("UIListLayout", {
			FillDirection = if horizontal
				then Enum.FillDirection.Horizontal
				else Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap or 0),
		}, parent)
	end
	local list = kit.list
	-- Theme's small radius, or a pill / circle with `full`.
	local function round(node: any, full: boolean?)
		local radius = if full then UDim.new(1, 0) else UDim.new(0, T.radius.small)
		make("UICorner", { CornerRadius = radius }, node)
	end
	function kit.label(name: string, role: string, h: number, parent: any): any
		return make("TextLabel", {
			Name = name,
			Size = UDim2.new(1, 0, 0, h),
			BackgroundTransparency = 1,
			FontFace = T.font(role, opts.Font, Enum),
			TextSize = T.size(role, opts.phone),
			TextColor3 = hex(base.ink),
			TextWrapped = true,
		}, parent)
	end
	local label = kit.label

	-- The flame: two teardrops, each a circle with a square standing on its centre (the
	-- square's sides are the circle's tangents, so the two read as one cut shape).
	function kit.flame(parent: any): any
		local flame = box("Flame", 28, 30, nil, parent)
		local layers = {}
		for i, r in { 9, 5 } do
			local layer = box(`Flame{i}`, 28, 28, nil, flame)
			list(layer, false, -math.round(0.79 * r)).VerticalAlignment =
				Enum.VerticalAlignment.Bottom
			box("Tip", r, r, base.accent, layer).Rotation = 45
			local bulb = box("Bulb", r * 2, r * 2, base.accent, layer)
			bulb.LayoutOrder = 1 -- under the tip
			round(bulb, true)
			-- The inner flame sits a little up inside the outer, as a cut-out layer does.
			make("UIPadding", { PaddingBottom = UDim.new(0, 2 * (i - 1)) }, layer)
			layers[i] = layer
		end
		return layers
	end
	-- Lit (accent outside, gold inside) while the streak is protected, else cold paper.
	function kit.light(layers: any, lit: boolean)
		local cold = T.mix(base.paper, base.ink, 0.35)
		for i, colour in
			{ if lit then base.accent else cold, if lit then base.premium else base.paper }
		do
			for _, part in layers[i]:GetChildren() do
				if part:IsA("Frame") then
					part.BackgroundColor3 = hex(colour)
				end
			end
		end
	end

	-- The day-7 gift: a box and lid tied with paper ribbon, under a two-loop bow.
	local function gift(parent: any): any
		local art = box("Gift", 40, 30, nil, parent)
		list(art, false, -1)
		local bow = box("Bow", 22, 9, nil, art)
		list(bow, true, -3)
		for _ = 1, 2 do
			box("Loop", 8, 8, base.paper, bow).Rotation = 45
		end
		local parts = { { name = "Lid", w = 34, h = 8 }, { name = "Box", w = 28, h = 14 } }
		for i, part in parts do
			local piece = box(part.name, part.w, part.h, base.close, art)
			piece.LayoutOrder = i
			make("UIStroke", { Color = hex(base.ink), Thickness = T.stroke.hairline }, piece)
			list(piece, true)
			box("Ribbon", 6, part.h, base.paper, piece)
		end
		return art
	end

	-- The track (Persia, 12-27: "it should be like a timeline"); `y` is the circles' centre.
	function kit.track(parent: any, y: number): any
		local track = box("Track", 0, 0, nil, parent)
		track.Size = UDim2.new(1, 0, 0, TicketArt.HEIGHT)
		-- A see-through ink track under a white fill reads on any panel colour.
		local line = box("Line", 0, 6, base.ink, track)
		line.BackgroundTransparency = 0.55
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.Position = UDim2.new(1 / 14, 0, 0, y) -- device-check: ignore (through the circles)
		line.Size = UDim2.new(6 / 7, 0, 0, 6) -- device-check: ignore (a 6 px line, Scale-wide)
		round(line, true)
		local fill = box("Fill", 0, 6, base.chalk, line)
		fill.Size = UDim2.fromScale(0, 1)
		round(fill, true)
		local nodes = box("Nodes", 0, 0, nil, track)
		nodes.Size, nodes.ZIndex = UDim2.fromScale(1, 1), 2
		list(nodes, true)
		return { root = track, fill = fill, nodes = nodes }
	end
	function kit.progress(track: any, upTo: number)
		track.fill.Size = UDim2.fromScale(math.clamp((upTo - 1) / 6, 0, 1), 1)
	end

	-- One day: label, circle (tick once claimed), reward and Claim chip; the column is the tap.
	function kit.ticket(k: number, big: boolean, stampText: string, parent: any, icon: any?): any
		local hit = make("TextButton", {
			Name = `Ticket{k}`,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.new(1 / 7, 0, 1, 0),
			LayoutOrder = k,
		}, parent)
		make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, hit)
		local face = box("Face", 0, 0, nil, hit)
		face.Size = UDim2.fromScale(1, 1)
		list(face, false, 3).VerticalAlignment = Enum.VerticalAlignment.Top
		local day = label("Day", "label", 18, face)
		local size = if big then TicketArt.BIG else TicketArt.DISC
		local disc = box("Disc", size, size, base.paper, face)
		disc.LayoutOrder = 1
		round(disc, true)
		local edge = make("UIStroke", { Thickness = T.stroke.regular }, disc)
		if big then
			local present = gift(disc)
			present.AnchorPoint = Vector2.new(0.5, 0.5)
			present.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the circle)
		elseif icon then -- the reward's currency medallion (Persia, 12-27: an icon in each circle)
			icon.Name, icon.AnchorPoint = "Reward", Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the circle)
			icon.Size, icon.Parent = UDim2.fromScale(0.7, 0.7), disc
		end
		local stamp = box("Stamp", size, size, nil, disc) -- the tick: two white strokes
		stamp.Size, stamp.ZIndex = UDim2.fromScale(1, 1), 3
		stamp:SetAttribute("Label", stampText)
		for _, arm in { { 0.13, 0.3, 0.36, 0.56, -45 }, { 0.13, 0.56, 0.58, 0.47, 40 } } do
			local stroke = box("Arm", 0, 0, base.chalk, stamp)
			stroke.AnchorPoint = Vector2.new(0.5, 0.5)
			stroke.Size, stroke.Rotation = UDim2.fromScale(arm[1], arm[2]), arm[5]
			stroke.Position = UDim2.fromScale(arm[3], arm[4]) -- device-check: ignore (the tick's art)
			round(stroke, true)
		end
		local reward = label("Reward", "number", 22, face)
		local foot = label("Foot", "label", 22, face)
		reward.LayoutOrder, foot.LayoutOrder, foot.Size = 2, 3, UDim2.new(1, -6, 0, 22)
		round(foot, true)
		return {
			hit = hit,
			edge = edge,
			disc = disc,
			day = day,
			reward = reward,
			foot = foot,
			stamp = stamp,
		}
	end

	-- Colour a node for its StreakCalendar state; `foot` is its chip text ("" for none).
	function kit.paint(tk: any, state: string, big: boolean, foot: string)
		local today, done = state == "today", state == "claimed"
		local fill = if done then base.buy elseif big then base.premium else base.paper
		tk.disc.BackgroundColor3 = hex(fill)
		tk.disc.BackgroundTransparency = if state == "locked" and not big then 0.25 else 0
		tk.edge.Color = hex(if today then base.accent elseif done then base.chalk else base.ink)
		tk.edge.Thickness = if today then T.stroke.bold else T.stroke.regular
		for _, art in { tk.disc:FindFirstChild("Gift"), tk.disc:FindFirstChild("Reward") } do
			art.Visible = not done -- the tick takes its place once claimed
		end
		tk.day.TextColor3, tk.reward.TextColor3 = hex(base.chalk), hex(base.chalk)
		tk.foot.Text, tk.foot.BackgroundTransparency = foot, if today then 0 else 1
		tk.foot.BackgroundColor3 = hex(base.accent)
		tk.foot.TextColor3 = hex(base.chalk)
		tk.stamp.Visible = done
		tk.hit.Selectable, tk.hit.Active = today, today -- only today's node takes a tap or pad
	end

	return kit
end

return TicketArt
