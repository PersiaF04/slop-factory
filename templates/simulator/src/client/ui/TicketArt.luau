--!strict
-- Paper-ticket art for the streak calendar (#1183), all original and built from Frames on the
-- Theme tokens (no images, no emoji): a ticket with a perforated stub and a tilted rubber
-- stamp. Shapes come from layouts, never hand-placed positions. `paint` colours a ticket for
-- its state.
local TicketArt = {}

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

	-- One ticket: a tappable paper face (day, perforation, reward, footer) and the stamp
	-- layered over it; a big one spans two columns. `stampText` is the string table's "claimed".
	function kit.ticket(k: number, big: boolean, stampText: string, parent: any): any
		local hit = make("TextButton", {
			Name = `Ticket{k}`,
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.new(if big then 0.5 else 0.25, if big then -4 else -5, 1, 0),
			LayoutOrder = k,
			BorderSizePixel = 0,
		}, parent)
		round(hit)
		make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, hit)
		local edge = make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hit)
		local face = box("Face", 0, 0, nil, hit)
		face.Size = UDim2.fromScale(1, 1)
		list(face, false, 2)
		local day = label("Day", "label", 18, face)
		local perf = box("Perforation", 0, 4, nil, face)
		perf.Size, perf.LayoutOrder = UDim2.new(1, -12, 0, 4), 1
		list(perf, true, 5)
		for _ = 1, 6 do
			round(box("Dot", 4, 4, base.kraft, perf), true)
		end
		local reward = label("Reward", "number", if big then 20 else 26, face)
		local foot = label("Foot", "label", 18, face)
		reward.LayoutOrder, foot.LayoutOrder, foot.Size = 3, 4, UDim2.new(1, -8, 0, 18)
		round(foot)
		local over = box("StampLayer", 0, 0, nil, hit) -- over the face, tilted as if hand-pressed
		over.Size, over.ZIndex = UDim2.fromScale(1, 1), 3
		list(over)
		local stamp = box("Stamp", 72, 30, nil, over)
		stamp.Rotation = -14
		round(stamp)
		make("UIStroke", { Color = hex(base.close), Thickness = T.stroke.bold }, stamp)
		local ink = label("Ink", "label", 30, stamp)
		ink.TextColor3, ink.Text = hex(base.close), stampText
		return { hit = hit, edge = edge, day = day, reward = reward, foot = foot, stamp = stamp }
	end

	-- Colour a ticket for its StreakCalendar state; `foot` is its footer text ("" for none).
	function kit.paint(tk: any, state: string, big: boolean, foot: string)
		local surface = if big and state ~= "claimed" then "premium" else "paper"
		local dim = if state == "claimed" then 0.4 elseif state == "locked" then 0.2 else 0
		local today = state == "today"
		tk.hit.BackgroundColor3 = hex(T.mix(base[surface], base.kraft, dim))
		tk.edge.Color =
			hex(if today then base.accent elseif state == "next" then base.skyDeep else base.ink)
		tk.edge.Thickness = if today then T.stroke.bold else T.stroke.regular
		local ink = hex(T.textOn(base, surface))
		tk.day.TextColor3, tk.reward.TextColor3 = ink, ink
		tk.foot.Text, tk.foot.BackgroundTransparency = foot, if today then 0 else 1
		tk.foot.BackgroundColor3 = hex(base.accent)
		tk.foot.TextColor3 = if today then hex(T.textOn(base, "accent")) else ink
		tk.stamp.Visible = state == "claimed"
		tk.hit.Selectable, tk.hit.Active = today, today -- only today's ticket takes a tap or pad
	end

	return kit
end

return TicketArt
