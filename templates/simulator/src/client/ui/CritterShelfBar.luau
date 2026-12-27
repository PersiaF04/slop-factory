--!strict
-- CritterShelfBar (#1209): the critter inventory's tool strip over the grid. Paper chips for
-- Equip Best and the sort, rarity and zone chips, then a capacity bar that warms as the
-- inventory fills. Chips only ask the server (EquipBest) or reorder the synced copy: the grid
-- reads Bar.order on each refresh. Built once at mount; a refresh only repaints.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bar = {}

-- What the grid reads on each refresh: the chips' sort and filters.
Bar.state = { sort = "power", rarity = nil :: string?, zone = nil :: string? }

local mounted: any = nil

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- uid -> LayoutOrder for the rows the chips keep; a filtered-out uid is absent.
function Bar.order(items: any): { [string]: number }
	local at = {}
	if not mounted then
		for uid in items do
			at[uid] = 1
		end
		return at
	end
	for i, row in mounted.shelf.view(mounted.config, items, Bar.state, mounted.petOf) do
		at[row.uid] = i
	end
	return at
end

function Bar.refresh(items: any)
	if mounted then
		mounted.repaint(items)
	end
end

-- env: { theme, motion }. deps: parent (a section frame), config, phone, petOf (Rules.pet),
-- colour(rarity) -> "#rrggbb", fire(remoteName), refresh() (repaints the grid). Returns the
-- chip builder, chip(order, fill, onTap, parent?), so CritterPick's chips match.
function Bar.mount(env: any, deps: any)
	local Shelf = require(ReplicatedStorage.Simulator.CritterShelf)
	local T, TEXT, phone, state = env.theme, Shelf.TEXT, deps.phone, Bar.state
	local K = T.base
	local strip = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, deps.parent)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true,
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, strip)
	local function chip(order: number, fill: string, onTap: () -> (), parent: any?): any
		local b = new("TextButton", {
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0.2, 0, 0, 44),
			AutoButtonColor = false,
			BackgroundColor3 = Color3.fromHex(K[fill]),
			TextColor3 = Color3.fromHex(T.textOn(K, fill)),
			FontFace = T.font("label", Font, Enum),
			TextSize = T.size("label", phone),
		}, parent or strip)
		new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, b)
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b)
		new("UIStroke", {
			Color = Color3.fromHex(K.ink),
			Thickness = T.stroke.regular,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, b)
		env.motion.press(b)
		b.Activated:Connect(onTap)
		return b
	end
	local rarities, zones, zoneName = {}, {}, {}
	for _, r in deps.config.collection.rarities do
		table.insert(rarities, r.name)
	end
	for _, z in deps.config.zones do
		table.insert(zones, z.id)
		zoneName[z.id] = z.name
	end
	local best = chip(1, "accent", function()
		deps.fire("EquipBest")
	end)
	best.Text = TEXT.equipBest
	local sort, rarity, zone
	local function label()
		sort.Text = TEXT.sort[state.sort]
		rarity.Text = state.rarity or TEXT.allRarities
		local stroke = rarity:FindFirstChildOfClass("UIStroke")
		stroke.Color = Color3.fromHex(if state.rarity then deps.colour(state.rarity) else K.ink)
		stroke.Thickness = if state.rarity then T.stroke.bold else T.stroke.regular
		zone.Text = if state.zone then zoneName[state.zone] else TEXT.allZones
	end
	local function pick(key: string, list: { string }, allowNil: boolean)
		return function()
			(state :: any)[key] = Shelf.cycle(list, (state :: any)[key], allowNil)
			label()
			deps.refresh()
		end
	end
	sort = chip(2, "paper", pick("sort", Shelf.SORTS :: any, false))
	rarity = chip(3, "paper", pick("rarity", rarities, true))
	zone = chip(4, "paper", pick("zone", zones, true))
	zone.Visible = #zones > 1
	label()
	-- The capacity bar: a kraft track, its fill on the tone token, the count over it.
	local track = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 3, -- under CritterPick's selection row
		BackgroundColor3 = Color3.fromHex(K.kraft),
	}, deps.parent)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	new("UIStroke", { Color = Color3.fromHex(K.ink), Thickness = T.stroke.regular }, track)
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local count = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = T.font("number", Font, Enum),
		TextSize = T.size("label", phone),
		TextColor3 = Color3.fromHex(K.chalk),
		ZIndex = 2,
	}, track)
	new("UIStroke", { Color = Color3.fromHex(K.ink), Thickness = T.stroke.hairline }, count)
	mounted = {
		shelf = Shelf,
		config = deps.config,
		petOf = deps.petOf,
		repaint = function(items: any)
			local n = 0
			for _ in items do
				n += 1
			end
			local cap = deps.config.inventory.capacity
			local at, tone = Shelf.capacity(n, cap)
			fill.BackgroundColor3 = Color3.fromHex(K[tone])
			env.motion.tween(fill, "fade", { Size = UDim2.fromScale(at, 1) }) -- snaps when gated
			count.Text = string.format(TEXT.capacity, n, cap)
		end,
	}
	return chip
end

return Bar
