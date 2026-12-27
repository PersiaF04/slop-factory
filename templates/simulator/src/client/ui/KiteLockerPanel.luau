--!strict
-- Kite Locker panel (#1191): the KiteStage with the picked kite flying, its name, where it comes
-- from, its stats and an Equip button, then a KiteCard grid of every kite, owned ones first.
-- Equip only asks the server (EquipEventKite, ownership checked there); the panel repaints
-- when the Upgrade, EventKites and EventKite attributes it mirrors change. Closing the card
-- gives the stage's viewport back. Mount it on a list() card.

local KiteLockerPanel = {}

-- The kite to show after a refresh: the same one if it is still listed, else the one flying.
function KiteLockerPanel.pick(entries: { any }, key: string?): any?
	local flying = nil
	for _, e in entries do
		if e.key == key then
			return e
		end
		flying = flying or (e.flying and e)
	end
	return flying or entries[1]
end

-- The Equip button's words and fill token for an entry (`text` is KiteLocker.TEXT).
function KiteLockerPanel.action(entry: any, text: any): (string, string)
	if entry.flying then
		return text.flying, "buy"
	elseif entry.outgrown then
		return text.outgrown, "kraft"
	elseif not entry.owned then
		return text.locked, "ink"
	end
	return text.equip, "accent"
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- env: { theme, motion, fx }. deps: card, body (the card's ScrollingFrame list), config, tiers
-- (KiteTiers.TIERS or {}), phone, abilities(index) -> string, preview(entry) -> Model? (a fresh
-- model in kite space), equip(id?), step(fn) -> disconnect, iconArt, icons, art.
function KiteLockerPanel.mount(env: any, deps: any)
	local ui = script.Parent -- required here, so a Lune spec loads the pure parts above
	local KiteCard, KiteStage = require(ui.KiteCard), require(ui.KiteStage)
	local KiteLocker = require(game:GetService("ReplicatedStorage").Simulator.KiteLocker)
	local T, TEXT, phone = env.theme, KiteLocker.TEXT, deps.phone
	local base = T.base
	local cardEnv = { theme = T, tokens = base, motion = env.motion, text = TEXT }
	cardEnv.iconArt, cardEnv.icons, cardEnv.art = deps.iconArt, deps.icons, deps.art
	local function words(role: string, order: number): any
		return new("TextLabel", {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = T.font(role, Font, Enum),
			TextSize = T.size(role, phone),
			TextColor3 = Color3.fromHex(base.ink), -- reads on the bright menu-tinted paper
			TextWrapped = true,
		}, deps.body)
	end
	local stage = KiteStage.new(env, deps, deps.body, 1)
	local name = words("heading", 2)
	name.TextColor3 = Color3.fromHex(base.chalk) -- outlined in ink, like every card title
	new("UIStroke", { Thickness = T.stroke.regular, Color = Color3.fromHex(base.ink) }, name)
	local source, stats = words("label", 3), words("body", 4)
	local equip = new("TextButton", {
		LayoutOrder = 5,
		Size = UDim2.new(1, 0, 0, 52),
		FontFace = T.font("heading", Font, Enum),
		TextSize = T.size("heading", phone),
		AutoButtonColor = false,
	}, deps.body)
	new("UICorner", { CornerRadius = UDim.new(0, T.radius.small) }, equip)
	local rim = new("UIStroke", { Thickness = T.stroke.regular }, equip)
	rim.Color, rim.ApplyStrokeMode = Color3.fromHex(base.ink), Enum.ApplyStrokeMode.Border
	local count = words("label", 6)
	local grid = new("Frame", { LayoutOrder = 7, Size = UDim2.fromScale(1, 0) }, deps.body)
	grid.AutomaticSize, grid.BackgroundTransparency = Enum.AutomaticSize.Y, 1
	local cell = UDim2.new(0.31, 0, 0, 124) -- three across on a 390 px phone
	if not phone then
		cell = UDim2.new(0.23, 0, 0, 148) -- four on a tablet or desktop
	end
	new("UIGridLayout", {
		CellSize = cell,
		CellPadding = UDim2.new(0.02, 0, 0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, grid)

	local entries, chosen, cards = {}, nil :: any, {}
	local draw: () -> ()
	local function tapped(picked: any)
		chosen = picked
		draw()
	end
	function draw()
		chosen = KiteLockerPanel.pick(entries, chosen and chosen.key)
		local owned = 0
		for i, e in entries do
			owned += if e.owned then 1 else 0
			cards[i] = cards[i] or KiteCard.new(cardEnv, grid, i, phone, tapped)
			cards[i].paint(e, chosen ~= nil and e.key == chosen.key)
		end
		for i = #entries + 1, #cards do
			cards[i].hide()
		end
		count.Text = string.format(TEXT.owned, owned, #entries)
		if not chosen then
			return
		end
		name.Text, source.Text = chosen.name, chosen.sourceText
		local extra = if chosen.bonus
			then string.format(TEXT.bonus, tostring(chosen.bonus))
			else string.format(TEXT.abilities, deps.abilities(chosen.index))
		stats.Text = table.concat({ chosen.perk, extra }, "\n")
		local label, fill = KiteLockerPanel.action(chosen, TEXT)
		equip.Text, equip.BackgroundColor3 = label, Color3.fromHex(base[fill])
		equip.TextColor3 = Color3.fromHex(T.textOn(base, fill))
		if deps.card.Visible then -- a shut locker builds no preview
			stage.show(chosen.key, function()
				return deps.preview(chosen)
			end)
		end
	end
	env.motion.press(equip)
	equip.Activated:Connect(function()
		local ok, id = false, nil
		if chosen then
			ok, id = KiteLocker.intent(chosen)
		end
		if ok then
			deps.equip(id) -- the server checks ownership; EventKite's change repaints us
		end
	end)
	deps.card:GetPropertyChangedSignal("Visible"):Connect(function()
		if deps.card.Visible then
			env.motion.open(deps.card)
			draw()
		else
			stage.release() -- a shut locker never keeps a flying kite or its viewport
		end
	end)

	local panel = {}
	-- Repaint from the replicated Upgrade level, EventKites ids and EventKite id.
	function panel.refresh(level: number, owned: { string }, flying: string?)
		local state = { level = level, owned = owned, flying = flying }
		entries = KiteLocker.entries(deps.config, deps.tiers, state)
		draw()
	end
	return panel
end

return KiteLockerPanel
