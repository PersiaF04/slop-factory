--!strict
-- MinigamesPanel (#1562, Persia 12-27: "a way to access all the minigames from our gui"): the
-- Play card's grid, a bright card per shared/MinigameList entry: an icon (IconArt), the name, the
-- pitch, an open / opens-in chip and a big Go that names only the id (the server's GoMinigame
-- moves the player). Flat, no drop shadow, white text in a thin ink outline, taps 44 pt or more.
local MinigamesPanel = {}

MinigamesPanel.HUES = { "#ff6fae", "#2fd4ee", "#51e06b", "#ff9a2e", "#9b7bff", "#5cbcff" }
MinigamesPanel.CHIP = { open = "#12b886", shut = "#7048e8" }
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
	make(rbx, "UIGridLayout", {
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
		label(rbx, o, card, "Pitch", s(0.04, 0.38), s(0.92, 0.2), 18).Text = entry.pitch
		local chip, chipText = pill(card, "Frame", "Chip", 0.04, 18)
		local go, goText = pill(card, "TextButton", "Go", 0.52, 28)
		go.BackgroundColor3, go.Text, go.AutoButtonColor = hex(MinigamesPanel.GO), "", true
		goText.Text = o.list.TEXT.go
		local rim = make(rbx, "UIStroke", { Color = hex(MinigamesPanel.INK), Thickness = 2 }, go)
		rim.ApplyStrokeMode = rbx.Enum.ApplyStrokeMode.Border
		o.tap(go, function()
			o.go(entry.id)
		end)
		return { card = card, chip = chip, chipText = chipText }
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
		end
		for id, view in cards do
			view.card.Visible = shown[id] == true
		end
	end
	return panel
end

-- Mounts the grid in the Play card (`list` its scrolling body); the chips tick each second
-- while the card is open, on the server's clock and its HurricaneAt.
function MinigamesPanel.mount(env: any, o: { card: any, list: any })
	local RS = game:GetService("ReplicatedStorage")
	local IconArt, Icons = require(script.Parent.IconArt) :: any, require(RS.Simulator.Icons) :: any
	local theme = require(RS.Simulator.Theme) :: any
	local panel = MinigamesPanel.new(env, {
		list = require(RS.Simulator.MinigameList),
		config = require(RS.Simulator.Config),
		icon = function(name)
			return IconArt.new(
				{ rbx = env.rbx, motion = env.motion, theme = theme },
				Icons.ART[name]
			).frame
		end,
		go = function(id) -- the server checks the id and moves the player; the card gets out of the way
			local remote = RS:WaitForChild("Remotes"):FindFirstChild("GoMinigame") :: RemoteEvent?
			if remote then
				remote:FireServer(id)
				o.card.Visible = false
			end
		end,
		tap = function(button, fn)
			button.Activated:Connect(fn)
		end,
		font = theme.font("heading", env.rbx.Font, Enum),
	})
	panel.root.Parent = o.list
	local function sync()
		local at = workspace:GetAttribute("HurricaneAt")
		panel.sync(
			math.floor(workspace:GetServerTimeNow()),
			{ placeId = game.PlaceId, hurricaneAt = at }
		)
	end
	sync()
	task.spawn(function()
		while true do
			task.wait(1)
			if o.card.Visible then
				sync()
			end
		end
	end)
end

return table.freeze(MinigamesPanel)
