--!strict
-- MinigamesPanel (#1562, Persia 12-27: "a way to access all the minigames from our gui"): the
-- Play card's grid, a bright card per shared/MinigameList entry: an icon (IconArt), the name, the
-- pitch, an open / opens-in chip and a big Go that names only the id (the server's GoMinigame
-- moves the player). Flat, no drop shadow, white text in a thin ink outline, taps 44 pt or more.
local MinigamesPanel = {}

MinigamesPanel.HUES = { "#ff6fae", "#2fd4ee", "#51e06b", "#ff9a2e", "#9b7bff", "#5cbcff" }
MinigamesPanel.CHIP = { open = "#12b886", shut = "#7048e8" }
MinigamesPanel.WIDE = 680 -- px: two cards a row from here, one below so a pitch fits one line
MinigamesPanel.GO, MinigamesPanel.INK = "#ff5c5c", "#1e223c" -- the Go button; every outline
-- Each id's medallion from shared/Icons (Icons.ART), until the set draws one per minigame.
MinigamesPanel.ICONS = table.freeze({
	dive = "jump",
	rings = "breeze",
	tangle = "friends",
	rush = "train",
	race = "journey",
	pinata = "party",
	gust = "glide",
	obby = "quests",
	defence = "shards",
	raid = "static",
	hurricane = "spin",
	dune = "spice",
	afk = "clock",
})
export type Opts = {
	list: any, -- shared/MinigameList
	config: any,
	icon: (name: string) -> any, -- an IconArt frame for an Icons.ART name
	go: (id: string) -> (), -- fires GoMinigame
	tap: (button: any, fn: () -> ()) -> (),
	font: any, -- a Font for every label
}
local function make(rbx: any, class: string, props: { [string]: any }, parent: any): any
	local item = rbx.Instance.new(class)
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end
-- White text with a thin ink outline, scaled into its box but never below 14.
local function label(rbx: any, o: Opts, parent: any, name: string, at: any, size: any, max: number)
	local text = make(rbx, "TextLabel", {
		Name = name,
		Position = at,
		Size = size,
		BackgroundTransparency = 1,
		FontFace = o.font,
		TextColor3 = rbx.Color3.new(1, 1, 1),
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, parent)
	make(rbx, "UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = max }, text)
	make(rbx, "UIStroke", { Color = rbx.Color3.fromHex(MinigamesPanel.INK), Thickness = 1.5 }, text)
	return text
end

function MinigamesPanel.new(env: { rbx: any }, o: Opts)
	local rbx = env.rbx
	local UDim2, hex = rbx.UDim2, rbx.Color3.fromHex
	local s = UDim2.fromScale
	local root = make(rbx, "Frame", {
		Name = "Minigames",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = rbx.Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, nil)
	local grid = make(rbx, "UIGridLayout", {
		CellSize = UDim2.new(0.5, -6, 0, 184), -- two a row; the list scrolls on a short phone
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
	}, root)
	local cards: { [string]: any } = {}
	-- A 48 px pill along the card's foot (the chip, or the Go button) with its centred label.
	local function pill(card: any, class: string, name: string, x: number, max: number): (any, any)
		local box = make(rbx, class, {
			Name = name,
			Position = UDim2.new(x, 0, 1, -56), -- device-check: ignore (inside a card in the Play panel)
			Size = UDim2.new(0.44, 0, 0, 48), -- above the 44 pt touch floor
		}, card)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, box)
		local text = label(rbx, o, box, "Label", s(0.08, 0.12), s(0.84, 0.76), max)
		text.TextXAlignment = rbx.Enum.TextXAlignment.Center
		return box, text
	end
	local function build(entry: any, i: number): any
		local hue = MinigamesPanel.HUES[(i - 1) % #MinigamesPanel.HUES + 1]
		local card = make(rbx, "Frame", { Name = entry.id, BackgroundColor3 = hex(hue) }, root)
		make(rbx, "UICorner", { CornerRadius = rbx.UDim.new(0, 14) }, card)
		make(rbx, "UIStroke", { Color = hex(MinigamesPanel.INK), Thickness = 2 }, card)
		local icon = o.icon(MinigamesPanel.ICONS[entry.id] or "breeze")
		icon.Position, icon.Size = s(0.04, 0.05), s(0.22, 0.3) -- device-check: ignore (inside a card in the Play panel)
		icon.Parent = card
		label(rbx, o, card, "Title", s(0.3, 0.06), s(0.66, 0.26), 24).Text = entry.name
		local pitch = label(rbx, o, card, "Pitch", s(0.04, 0.38), s(0.92, 0.2), 18)
		pitch.Text, pitch.TextWrapped = entry.pitch, false -- one line: fit() widens the card
		local chip, chipText = pill(card, "Frame", "Chip", 0.04, 18)
		local go, goText = pill(card, "TextButton", "Go", 0.52, 28)
		go.BackgroundColor3, go.Text, go.AutoButtonColor = hex(MinigamesPanel.GO), "", true
		goText.Text = o.list.TEXT.go
		local rim = make(rbx, "UIStroke", { Color = hex(MinigamesPanel.INK), Thickness = 2 }, go)
		rim.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
		local view: any = {
			card = card,
			chip = chip,
			chipText = chipText,
			go = go,
			goText = goText,
			ready = true,
		}
		o.tap(go, function()
			if view.ready and not view.pending then -- a sent Go waits on its GoReply (#1759)
				o.go(entry.id)
			end
		end)
		return view
	end
	local panel = { root = root, cards = cards }
	-- Rebuilds nothing: each id's card is made once, then shown, ordered and re-chipped.
	function panel.sync(now: number, state: any?)
		local shown = {}
		for i, entry in o.list.list(o.config, now, state) do
			local view = cards[entry.id] or build(entry, i)
			cards[entry.id], shown[entry.id] = view, true
			view.card.LayoutOrder, view.card.Visible = i, true
			view.chipText.Text = entry.chip
			view.chip.BackgroundColor3 =
				hex(MinigamesPanel.CHIP[if entry.open then "open" else "shut"])
			view.ready = entry.go == "pad" or entry.open
			if view.pending then -- a reply lost in flight can't leave the button stuck
				view.pending -= 1
				if view.pending <= 0 then
					view.pending, view.goText.Text = nil, o.list.TEXT.go
				end
			end
			view.go.BackgroundColor3 =
				hex(if view.ready then MinigamesPanel.GO else MinigamesPanel.CHIP.shut)
		end
		for id, view in cards do
			view.card.Visible = shown[id] == true
		end
	end
	-- The remote accepted a Go tap: the button holds an ellipsis until the reply lands.
	function panel.pending(id: string)
		local view = cards[id]
		if view then
			view.pending, view.goText.Text = 4, "…"
		end
	end
	-- A GoReply for a tap: clear the pending state; returns ok so the mount can fold the card.
	function panel.replied(answer: any): boolean
		local view = answer and cards[answer.id]
		if view and view.pending then
			view.pending, view.goText.Text = nil, o.list.TEXT.go
		end
		return answer ~= nil and answer.ok == true
	end
	-- Two cards a row on a wide panel, one on a narrow one (a portrait phone).
	function panel.fit(width: number)
		grid.CellSize = UDim2.new(1, 0, 0, 184)
		if width >= MinigamesPanel.WIDE then
			grid.CellSize = UDim2.new(0.5, -6, 0, 184)
		end
	end
	return panel
end

-- The live game's side of mount: Config, art, the GoMinigame remote and the server's clock.
function MinigamesPanel.roblox(env: any): any
	local RS = game:GetService("ReplicatedStorage")
	local IconArt, Icons = require(script.Parent.IconArt) :: any, require(RS.Simulator.Icons) :: any
	local theme = require(RS.Simulator.Theme) :: any
	return {
		list = require(RS.Simulator.MinigameList),
		config = require(RS.Simulator.Config),
		icon = function(name: string): any
			return IconArt.new(
				{ rbx = env.rbx, motion = env.motion, theme = theme },
				Icons.ART[name]
			).frame
		end,
		font = theme.font("heading", env.rbx.Font, Enum),
		fire = function(id: string) -- the server checks the id and moves the player
			local remote = RS:WaitForChild("Remotes"):FindFirstChild("GoMinigame") :: RemoteEvent?
			if remote then
				remote:FireServer(id)
			end
			return remote ~= nil
		end,
		now = function(): number
			return math.floor(workspace:GetServerTimeNow())
		end,
		state = function(): any
			return { placeId = game.PlaceId, hurricaneAt = workspace:GetAttribute("HurricaneAt") }
		end,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		resized = function(gui: any, fn: (width: number) -> ()) -- now and on each change
			gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				fn(gui.AbsoluteSize.X)
			end)
			fn(gui.AbsoluteSize.X)
		end,
		every = function(fn: () -> ())
			task.spawn(function()
				while true do
					task.wait(1)
					fn()
				end
			end)
		end,
	}
end

-- Mounts the grid in the Play card (`list` its scrolling body): Go fires and gets the card out
-- of the way, the layout follows the card's width, and the chips tick each second while open.
function MinigamesPanel.mount(env: any, o: { card: any, list: any }, d: any?): any
	local live = d or MinigamesPanel.roblox(env)
	local panel -- Go's closure reads it after new() returns
	panel = MinigamesPanel.new(env, {
		list = live.list,
		config = live.config,
		icon = live.icon,
		font = live.font,
		go = function(id)
			if live.fire(id) then -- no silent taps: the button pends until the GoReply lands
				panel.pending(id)
			end
		end,
		tap = live.tap,
	})
	-- An ok reply folds the card (the player is going); a refusal leaves it up for the toast.
	local replied = panel.replied
	function panel.replied(answer: any): boolean
		local ok = replied(answer)
		if ok then
			o.card.Visible = false
		end
		return ok
	end
	panel.root.Parent = o.list
	if not d then -- the live card: the Daily pick (#1756 U-DAILY) sits under the grid
		panel.root.LayoutOrder = 1
		local Device = require(game:GetService("ReplicatedStorage").Framework.device.Device) :: any
		local at = { card = o.card, list = o.list, dev = Device.read() }
		at.icon = function(id: string)
			return live.icon(MinigamesPanel.ICONS[id] or "breeze")
		end
		require(script.Parent.DailyCard).mount(env, at)
		require(script.Parent.TrioCard).mount(env, at) -- the Daily Trio (#888) tops the list
	end
	live.resized(o.list, panel.fit)
	panel.sync(live.now(), live.state())
	live.every(function()
		if o.card.Visible then
			panel.sync(live.now(), live.state())
		end
	end)
	return panel
end

return table.freeze(MinigamesPanel)
