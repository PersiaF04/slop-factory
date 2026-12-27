--!strict
-- CritterPick (#1209): the critter grid's select mode. Select turns a tap into a pick (up to
-- CritterShelf.BATCH), Lock locks or unlocks the picks in one LockCritters, and Release asks
-- on a paper confirm slip before one ReleaseCritters. Locked critters wear a drawn padlock,
-- picks an accent outline. The server decides what goes (shared/CritterShelf); this only asks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pick = {}

Pick.state = { selecting = false, picked = {} :: { string } }

local mounted: any = nil

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- Select mode eats the tap: the critter joins or leaves the picks. False outside it.
function Pick.tap(uid: string): boolean
	local state = Pick.state
	if not (mounted and state.selecting) then
		return false
	end
	local i = table.find(state.picked, uid)
	if i then
		table.remove(state.picked, i)
	elseif #state.picked < mounted.batch then
		table.insert(state.picked, uid)
	end
	mounted.refresh()
	return true
end

-- A cell's marks: the drawn padlock (a ring shackle over a gold body) on the left edge, clear
-- of CritterCell's corner badges, count and tag, and the pick outline.
function Pick.decorate(cell: any, uid: string, item: any)
	if not mounted then
		return
	end
	local T = mounted.theme
	local K = T.base
	if item.locked then
		local shackle = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.14, 0.44), -- device-check: ignore (inside a slot-placed cell)
			Size = UDim2.fromScale(0.13, 0.13),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, cell)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, shackle)
		new("UIStroke", { Color = Color3.fromHex(K.ink), Thickness = T.stroke.bold }, shackle)
		local body = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.14, 0.39), -- device-check: ignore (inside a slot-placed cell)
			Size = UDim2.fromScale(0.2, 0.16),
			BackgroundColor3 = Color3.fromHex(K.premium),
			ZIndex = 5,
		}, cell)
		new("UICorner", { CornerRadius = UDim.new(0, T.radius.small / 2) }, body)
		new("UIStroke", { Color = Color3.fromHex(K.ink), Thickness = T.stroke.regular }, body)
	end
	if Pick.state.selecting and table.find(Pick.state.picked, uid) then
		new("UIStroke", {
			Color = Color3.fromHex(K.accent),
			Thickness = T.stroke.bold,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, cell)
	end
end

function Pick.refresh(items: any)
	if mounted then
		mounted.repaint(items)
	end
end

-- env: { theme, motion }. deps: parent (the tools section), phone, chip (CritterShelfBar.mount's),
-- fire(remoteName, ...), refresh() (repaints the grid).
function Pick.mount(env: any, deps: any)
	local Shelf = require(ReplicatedStorage.Simulator.CritterShelf)
	local T, TEXT, state = env.theme, Shelf.TEXT, Pick.state
	local K, items = T.base, {}
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, deps.parent)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true,
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local function chip(parent: any, order: number, fill: string, onTap: () -> ()): any
		return deps.chip(order, fill, onTap, parent)
	end
	local function never(_uid: string): boolean
		return false
	end
	-- The confirm slip: a paper card that asks before anything goes for good.
	local slip = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromHex(K.paper),
		LayoutOrder = 4,
		Visible = false,
	}, deps.parent)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.large) }, slip)
	new("UIStroke", { Color = Color3.fromHex(K.ink), Thickness = T.stroke.regular }, slip)
	new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }, slip)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true,
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, slip)
	local ask = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.Y, -- a long translation wraps onto a second line
		BackgroundTransparency = 1,
		TextWrapped = true,
		TextColor3 = Color3.fromHex(T.textOn(K, "paper")),
		FontFace = T.font("body", Font, Enum),
		TextSize = T.size("body", deps.phone),
	}, slip)
	local function closeSlip()
		env.motion.close(slip, function()
			slip.Visible = false
		end)
	end
	chip(slip, 2, "paper", closeSlip).Text = TEXT.no
	local yes = chip(slip, 3, "close", function()
		local gone = Shelf.releasable(items, state.picked, never)
		if #gone > 0 then
			deps.fire("ReleaseCritters", table.unpack(gone))
		end
		state.selecting = false
		table.clear(state.picked)
		closeSlip()
		deps.refresh()
	end)
	yes.Text = TEXT.yes
	local select = chip(row, 1, "skyDeep", function()
		state.selecting = not state.selecting
		table.clear(state.picked)
		slip.Visible = false
		deps.refresh()
	end)
	local lock: any
	lock = chip(row, 2, "paper", function()
		if #state.picked > 0 then -- the whole selection in one call; the server checks each
			deps.fire("LockCritters", lock.Text == TEXT.lock, table.unpack(state.picked))
		end
	end)
	local release = chip(row, 3, "close", function()
		local n = #Shelf.releasable(items, state.picked, never)
		if n > 0 then
			ask.Text = string.format(TEXT.confirm, n)
			slip.Visible = true
			env.motion.open(slip)
		end
	end)
	mounted = {
		theme = T,
		batch = Shelf.BATCH,
		refresh = deps.refresh,
		repaint = function(synced: any)
			items = synced or {}
			for i = #state.picked, 1, -1 do -- a released or traded critter drops out
				if not items[state.picked[i]] then
					table.remove(state.picked, i)
				end
			end
			local allLocked = #state.picked > 0
			for _, uid in state.picked do
				allLocked = allLocked and items[uid].locked == true
			end
			select.Text = if state.selecting then TEXT.done else TEXT.select
			lock.Text = if allLocked then TEXT.unlock else TEXT.lock
			release.Text =
				string.format(TEXT.release, #Shelf.releasable(items, state.picked, never))
			lock.Visible, release.Visible = state.selecting, state.selecting
		end,
	}
end

return Pick
