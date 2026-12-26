-- Simulator client: mobile-first UI. Scale-based layout, text that scales, and on join only the
-- core loop (#722): the balance bar, the goal rail and the big Train button, with four top-bar
-- menus (Shop, Index, Daily, Settings) whose panels start closed and open one at a time.
-- Shows server state and sends intents only.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Collectibles = require(ReplicatedStorage.Framework.Collectibles)
local Config = require(ReplicatedStorage.Simulator.Config)
local DailySpin = require(ReplicatedStorage.Framework.DailySpin)
local Cues = require(ReplicatedStorage.Framework.Cues)
local DevOverlay = require(ReplicatedStorage.Framework.DevOverlay)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local GoalRail = require(ReplicatedStorage.Framework.GoalRail)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local LiveEvents = require(ReplicatedStorage.Framework.LiveEvents)
local Odds = require(ReplicatedStorage.Framework.Odds)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local RandomPolicy = require(ReplicatedStorage.Framework.RandomPolicy)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)
local StatusScreens = require(ReplicatedStorage.Framework.StatusScreens)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Slots = require(ReplicatedStorage.Simulator.Slots)
local SessionHooks = require(ReplicatedStorage.Framework.SessionHooks)
local Style = require(ReplicatedStorage.Framework.Style)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local Topbar = require(ReplicatedStorage.Framework.Topbar)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "SimulatorUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)
-- One look for every node, the framework panels' too (#722): one font, a type scale from
-- 14 to the style's title size, one corner radius and themed buttons, never default grey.
local ink, paint = Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 150, 60)
local shade = Color3.fromRGB(30, 34, 60)
local function skin(node: any)
	local text = node:IsA("TextLabel") or node:IsA("TextButton")
	if text then
		node.Font, node.TextColor3 = (Enum.Font :: any)[style.font], ink
		local fit = node:FindFirstChildOfClass("UITextSizeConstraint")
			or Instance.new("UITextSizeConstraint", node)
		fit.MinTextSize = math.max(fit.MinTextSize, 14)
		fit.MaxTextSize = Style.text(style, "title")
	end
	if node:IsA("TextButton") or node:IsA("ScrollingFrame") then
		node.BackgroundColor3 = if node:IsA("TextButton") then paint else shade
	end
	if text or node:IsA("Frame") or node:IsA("ScrollingFrame") then
		node.BorderSizePixel = 0
		if not node:FindFirstChildOfClass("UICorner") then
			Instance.new("UICorner", node).CornerRadius = UDim.new(0, Style.corner(style))
		end
	end
end
gui.DescendantAdded:Connect(function(node)
	task.defer(skin, node) -- once its own constraints are in
end)

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340).
remotes:WaitForChild("SetAccessibility")
local settings = Accessibility.defaults()
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
local access =
	AccessibilityPanel.mount(remotes, nil, { gui = gui, cas = ContextActionService, menu = true })

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function make(
	className: string,
	props: { [string]: any },
	parent: Instance,
	slot: Fit.Slot?,
	i: number?
): any
	local instance = Instance.new(className)
	if slot then
		Fit.apply(instance, slot, i)
	end
	for key, value in props do
		(instance :: any)[key] = value
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
			style.outline, Enum.ApplyStrokeMode.Border, instance
	end
	instance.Parent = parent
	return instance
end

-- A button at a slot, or a 44 pt row in a panel's list.
local function button(text: string, at: Fit.Slot | Instance, onClick: () -> ()): TextButton
	local slot = if typeof(at) == "Instance" then nil else at
	local parent = if typeof(at) == "Instance" then at else gui
	local b = make("TextButton", { Text = text, TextScaled = true }, parent, slot)
	if not slot then
		b.Size = UDim2.new(1, 0, 0, 44)
	end
	make("UISizeConstraint", { MinSize = Vector2.new(56, 44) }, b) -- touch-target minimum
	b.Activated:Connect(onClick)
	return b
end

-- Menu panels share Slots.panel, start closed and open one at a time (#722); `section` keeps
-- a refreshed group of rows apart inside one.
local function stack(frame: Instance)
	make(
		"UIListLayout",
		{ Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
		frame
	)
end
local function list(): ScrollingFrame
	local frame = make("ScrollingFrame", {
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		BackgroundTransparency = 0.15,
	}, gui, Slots.panel)
	stack(frame)
	return frame
end
local function section(parent: Instance, order: number): Frame
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
	}, parent)
	stack(frame)
	return frame
end
-- A framework panel moves into a scrolling panel of ours; either one showing shows both.
local function hosted(root: any): ScrollingFrame
	local frame = list()
	root.Parent, root.Size, root.AutomaticSize = frame, UDim2.new(1, 0, 0, 0), Enum.AutomaticSize.Y
	root.BackgroundTransparency = 1
	local function row(node: any) -- Scale-high rows of an auto-sized panel become 44 pt rows
		if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.Size.Y.Scale > 0 then
			node.Size = UDim2.new(1, 0, 0, 44)
		end
	end
	for _, node in root:GetDescendants() do
		row(node)
	end
	root.DescendantAdded:Connect(row)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		frame.Visible = root.Visible
	end)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		root.Visible = frame.Visible
	end)
	return frame
end
local shop, petsPanel = list(), list()
local roots: { [string]: any } = { shop = shop, pets = petsPanel } -- one open at a time

-- Balances along the top, from leaderstats.
local bar = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.4,
}, gui, Slots.bar)
local function refreshBar()
	local stats = player:FindFirstChild("leaderstats")
	local parts = {}
	for _, currency in Config.currencies do
		local value = stats and stats:FindFirstChild(currency)
		table.insert(parts, `{currency} {Rules.abbreviate(value and value.Value or 0)}`)
	end
	bar.Text = table.concat(parts, "   ")
end
-- Big train button in the thumb zone; everything else waits in the menus.
local trainButton = button("Train", Slots.train, function()
	remotes.Train:FireServer()
end)
local zoneIndex = 1
local refreshEgg: () -> ()
-- Per-zone eggs (#793): the egg of the zone in view, else the nearest open one below it.
local function currentEgg(): any
	return Rules.eggFor(Config, Config.zones[zoneIndex].id, function(zoneId)
		return player:GetAttribute(`Zone_{zoneId}`) == true
	end)
end
local function goToZone(step: number)
	zoneIndex = math.clamp(zoneIndex + step, 1, #Config.zones)
	local zone = Config.zones[zoneIndex]
	remotes.UnlockZone:FireServer(zone.id)
	remotes.EnterZone:FireServer(zone.id)
	refreshEgg()
end
local shopActions = section(shop, 1)
button("<", shopActions, function()
	goToZone(-1)
end)
button(">", shopActions, function()
	goToZone(1)
end)
local session = Rules.session() -- this session's confirmed gains, for the summary panel
-- Momentum: the server's Train combo over the button; every 5th level pops, the cap is a wow.
local comboLabel = make("TextLabel", {
	BackgroundTransparency = 1,
	TextScaled = true,
	Visible = false,
}, gui, Slots.combo)
make("UITextSizeConstraint", { MinTextSize = 14 }, comboLabel)
local comboLevel = 1
player:GetAttributeChangedSignal("Combo"):Connect(function()
	local level = player:GetAttribute("Combo") or 1
	comboLabel.Visible = level > 1
	comboLabel.Text = string.format(Rules.COMBO_TEXT, level)
	local rose = level > comboLevel
	comboLevel = level
	if rose and (level == Rules.COMBO.max or level % 5 == 0) then
		local kind = if level == Rules.COMBO.max then "wow" else "reward"
		Feedback.play(gui, "Combo", kind, { target = comboLabel, settings = settings })
	end
end)
-- Game feel (#295): every server-confirmed gain answers with Feedback. Breeze in is the
-- Train payoff (number pop, bar bounce), a new rebirth is a wow.
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	for _, value in stats:GetChildren() do
		local last = value.Value
		value.Changed:Connect(function(now)
			if value.Name == Config.train.currency and now > last then
				session.earned += now - last
				Feedback.play(
					gui,
					"Train",
					"reward",
					{ amount = now - last, target = trainButton, settings = settings }
				)
			end
			last = now
			refreshBar()
		end)
	end
	refreshBar()
end)
local rebirths = player:GetAttribute("Rebirths")
player:GetAttributeChangedSignal("Rebirths"):Connect(function()
	local now = player:GetAttribute("Rebirths")
	if rebirths ~= nil and now > rebirths then
		session.rebirths += 1
		Feedback.play(gui, "Rebirth", "wow", { target = bar, settings = settings })
	end
	rebirths = now
end)
local egg = button(`{Config.egg.name} {Rules.abbreviate(Config.egg.cost)}`, shopActions, function()
	remotes.HatchEgg:FireServer(currentEgg().id)
end)
button("Rebirth", shopActions, function()
	remotes.Rebirth:FireServer()
end)
-- Training upgrade (spec name and live price), in the Shop; a bought level pops, and every
-- milestone level is a wow.
local upgrade = button("", shopActions, function()
	remotes.Upgrade:FireServer()
end)
local level = player:GetAttribute("Upgrade") or 0
local function refreshUpgrade()
	local now = player:GetAttribute("Upgrade") or 0
	if now > level then
		local kind = if Rules.isMilestone(now) then "wow" else "reward"
		Feedback.play(gui, "Upgrade", kind, { target = upgrade })
	end
	level = now
	local price = Rules.abbreviate(Rules.upgradeCost(Config, now))
	local label = `{Config.upgrade.name} {price}` -- spec name and number only
	upgrade.Text = label
end
player:GetAttributeChangedSignal("Upgrade"):Connect(refreshUpgrade)
refreshUpgrade()
-- Funny fail (#295 game feel): the server says an egg tapped too early wobbled and bonked.
remotes:WaitForChild("EggFumble").OnClientEvent:Connect(function()
	Feedback.play(gui, "EggFumble", "fail", { target = egg, settings = settings })
end)

-- Index panel: tap a pet to equip or unequip it; during a trade, to offer it or take it back.
local pets = section(petsPanel, 1)
local items, trade, seenSync = {}, nil, false
local trading = section(petsPanel, 2)
local theirs = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 44),
	TextScaled = true,
	Visible = false,
}, trading)
local confirm = button("Confirm", trading, function()
	remotes.TradeConfirm:FireServer()
end)
local idle = paint
local cancel = button("Cancel", trading, function()
	remotes.TradeCancel:FireServer()
end)
local function refreshPets()
	for _, child in pets:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for uid, item in items do
		local offered = trade and table.find(trade.mine, uid)
		local name = Rules.petName(Config, item.id)
		local entry = make("TextButton", { Size = UDim2.new(1, 0, 0, 44), TextScaled = true }, pets)
		entry.Text = if offered then `[>] {name}` elseif item.equipped then `[x] {name}` else name
		entry.Activated:Connect(function()
			if not trade then
				remotes.Equip:FireServer(uid, not item.equipped)
				return
			end
			remotes.TradeOffer:FireServer(Rules.toggleOffer(trade.mine, uid))
		end)
	end
	theirs.Visible, confirm.Visible, cancel.Visible = trade ~= nil, trade ~= nil, trade ~= nil
	if trade then
		local mark = if trade.confirmed[2] then "✓ " else ""
		theirs.Text = mark
			.. (if #trade.theirs > 0 then table.concat(trade.theirs, ", ") else "…")
		confirm.BackgroundColor3 = if trade.confirmed[1] then Color3.new(0.3, 0.8, 0.4) else idle
	end
end
-- Notices share one line under the rail, the most urgent first: this player's hatch reveal,
-- other players' rare pulls, spin wins, offline earnings, the daily claim, Gust Hour (#722).
local notice = make("TextLabel", { TextScaled = true, Visible = false }, gui, Slots.notice)
make("UITextSizeConstraint", { MinTextSize = 14 }, notice)
local NOTICES, notes = { "reveal", "pull", "spin", "away", "daily", "gust" }, {}
local function note(kind: string, text: string?, hex: string?, seconds: number?)
	notes[kind] = if text then { text = text, colour = hex } else nil
	if text and seconds then
		task.delay(seconds, function()
			if notes[kind] and notes[kind].text == text then
				note(kind, nil)
			end
		end)
	end
	for _, k in NOTICES do
		local shown = notes[k]
		if shown then
			notice.Text, notice.Visible = shown.text, true
			notice.BackgroundColor3 = if shown.colour then Color3.fromHex(shown.colour) else shade
			notice.TextColor3 = if shown.colour then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
			return
		end
	end
	notice.Visible = false
end
-- Reveal for this player's hatch: rarity-coloured, and the rarer the pet the longer the
-- slow-mo hold before its name flips in (instant for the commonest, and with reduced motion).
local rarities = Config.collection.rarities
local function reveal(item: any)
	local pet = item and Rules.pet(Config, item.id)
	if not pet then
		return
	end
	local hex = RewardFx.rarityColour(rarities, pet.rarity)
	note("reveal", "?", hex)
	task.delay(
		Accessibility.tween(settings, RewardFx.revealSeconds(rarities, pet.rarity)),
		function()
			note("reveal", `{pet.rarity}: {pet.name}`, hex, 2)
		end
	)
end
-- Other players' rare pulls, server-wide (RewardFx only sends the toast-worthy ones).
remotes.RewardToast.OnClientEvent:Connect(function(event)
	local hex = RewardFx.rarityColour(rarities, event.rarity)
	note("pull", RewardFx.toastText(event.player, event.item, event.rarity), hex, 4)
end)
remotes.InventorySync.OnClientEvent:Connect(function(synced)
	-- The first sync is the saved inventory, not new pets.
	local fresh: { any } = if seenSync then Rules.hatchFeel(Config, items, synced or {}) else {}
	session.hatched += #fresh
	for _, hatched in fresh do
		Feedback.play(gui, "HatchEgg", hatched.kind, { target = egg, settings = settings })
		reveal((synced or {})[hatched.uid])
	end
	seenSync, items = true, synced or {}
	refreshPets()
end)
remotes.TradeSync.OnClientEvent:Connect(function(view)
	if view and not trade and not petsPanel.Visible then
		Panels.toggle(roots, "pets") -- a trade opened: show what is on offer
	end
	trade = view
	refreshPets()
end)
refreshPets() -- hides the trade controls until a trade opens

-- Goal rail (#295 part 17): next egg, next zone, next rebirth, then the index; bars ease
-- toward live progress, glow past 80% and flash on completion as the next goal slides in.
local rail, slots, railShown = GoalRail.new(), {}, {}
local glow, flashUntil = Color3.fromRGB(255, 205, 70), {}
for i = 1, GoalRail.MAX_SLOTS do
	local frame = make("Frame", {
		BackgroundTransparency = 0.5,
	}, gui, Slots.goals, i)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, frame)
	fill.BackgroundColor3 = Color3.fromRGB(90, 200, 120)
	local label = make("TextLabel", { Size = UDim2.fromScale(1, 1), TextScaled = true }, frame)
	label.BackgroundTransparency = 1
	make("UITextSizeConstraint", { MinTextSize = 14 }, label)
	slots[i] = { frame = frame, fill = fill, label = label, idle = frame.BackgroundColor3 }
end
task.spawn(function()
	while true do
		local stats = player:FindFirstChild("leaderstats")
		local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
		local seen = { balance = if balance then balance.Value else 0, unlocked = {}, pets = {} }
		seen.rebirths, seen.hatched = player:GetAttribute("Rebirths") or 0, 0
		seen.upgrade = player:GetAttribute("Upgrade") or 0
		for _, zone in Config.zones do
			seen.unlocked[zone.id] = player:GetAttribute(`Zone_{zone.id}`) == true
		end
		for _, item in items do
			seen.pets[item.id], seen.hatched = true, seen.hatched + 1
		end
		seen.full, seen.egg = seen.hatched >= Config.inventory.capacity, currentEgg()
		local shown = GoalRail.step(rail, Rules.goals(Config, seen), 0.1)
		railShown = shown
		for i, slot in slots do
			local goal = shown[i]
			slot.frame.Visible = goal ~= nil
			if goal then
				flashUntil[i] = if goal.effect == "celebrate"
					then os.clock() + 0.6
					else flashUntil[i]
				local lit = goal.effect == "pulse" or os.clock() < (flashUntil[i] or 0)
				slot.label.Text = `{goal.horizon}: {goal.text}`
				slot.fill.Size = UDim2.fromScale(goal.fill, 1)
				slot.frame.BackgroundColor3 = if lit then glow else slot.idle
			end
		end
		task.wait(0.1)
	end
end)
-- Session summary (#295 part 20): what this session earned and the gap to the next zone or
-- rebirth, one tap away whenever the player pauses; tap again to close.
local sessionPanel = make("TextLabel", {
	TextScaled = true,
	Visible = false,
}, gui, Slots.panel)
make("UITextSizeConstraint", { MinTextSize = 14 }, sessionPanel)
roots.session = sessionPanel
local settingsRows = section(access.root, 100) -- under the accessibility rows
button(Rules.SESSION.button, settingsRows, function()
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
	local seen = { balance = if balance then balance.Value else 0, unlocked = {} }
	seen.rebirths = player:GetAttribute("Rebirths") or 0
	for _, zone in Config.zones do
		seen.unlocked[zone.id] = player:GetAttribute(`Zone_{zone.id}`) == true
	end
	local lines = SessionHooks.summary(
		Rules.sessionGains(Config, session),
		Rules.sessionMilestone(Config, seen),
		Rules.OFFLINE.cap
	)
	sessionPanel.Text = table.concat(lines, "\n")
	Panels.toggle(roots, "session")
end)

-- Free daily spin (#295 come-back hooks): earned by a few minutes of play each server day, shown
-- with its odds before the tap; the server rolls and pays, the client only asks and celebrates.
-- Both sit in the Daily menu, under the streak (the streak panel never opens by itself).
remotes:WaitForChild("StreakSync")
local streakPanel =
	StreakPanel.mount(remotes, nil, { gui = gui, cas = ContextActionService, menu = true })
local spinRows = section(streakPanel.root, 100)
local spinButton = button("", spinRows, function()
	remotes.Spin:FireServer()
end)
local function refreshSpin()
	local left = player:GetAttribute("SpinLeft")
	local text = Rules.SPIN_TEXT
	spinButton.Visible = left ~= nil and left >= 0
	spinButton.Text = if left == 0
		then text.ready
		else string.format(
			text.wait,
			SessionHooks.countdown(os.time() + (left or 0), os.time())
		)
end
player:GetAttributeChangedSignal("SpinLeft"):Connect(refreshSpin)
refreshSpin()
for _, row in DailySpin.rows(Rules.SPIN.prizes) do
	make("TextLabel", { Size = UDim2.new(1, 0, 0, 32), TextScaled = true, Text = row }, spinRows)
end
remotes:WaitForChild("SpinResult").OnClientEvent:Connect(function(name: string, amount: number)
	local jackpot = name == Rules.SPIN.prizes[#Rules.SPIN.prizes].name
	local kind = if jackpot then "wow" else "reward"
	Feedback.play(gui, "Spin", kind, { amount = amount, target = spinButton, settings = settings })
	local currency = Config.train.currency
	note(
		"spin",
		string.format(Rules.SPIN_TEXT.won, name, Rules.abbreviate(amount), currency),
		nil,
		4
	)
end)

-- DEV-only tuning overlay (#587): Studio or the DEV place; read-only, so nothing reaches the server.
local rate = DevOverlay.rate()
DevOverlay.mount(
	-- Config has no DEV place id until the factory emits one from spec.publish, so Studio only.
	DevOverlay.enabled(game.PlaceId, nil, game:GetService("RunService"):IsStudio()),
	ReplicatedStorage:FindFirstChild("DevVendor")
		and ReplicatedStorage.DevVendor:FindFirstChild("Iris"),
	"Dev overlay",
	function()
		local stats = player:FindFirstChild("leaderstats")
		local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
		local perMinute = DevOverlay.sample(rate, os.clock(), if balance then balance.Value else 0)
		local boosts = Rules.eventBonuses(LiveEvents, os.time())
		local rows = {
			`{Config.train.currency}/min: {Rules.abbreviate(perMinute)}`,
			`rebirths {player:GetAttribute("Rebirths") or 0}, upgrade {player:GetAttribute(
				"Upgrade"
			) or 0}, luck x{player:GetAttribute("Luck") or 1}`,
			`event boosts: {if #boosts > 0 then table.concat(boosts, " + ") else "none"} ({Rules.gustBanner(
				Config,
				os.time()
			)})`,
		}
		for _, goal in railShown do
			table.insert(rows, `{goal.horizon}: {goal.text} {math.floor(goal.fill * 100)}%`)
		end
		return rows
	end
)
-- Trade asks the nearest other player; the trade opens once they tap Trade too.
button("Trade", trading, function()
	local others = {}
	for _, other in Players:GetPlayers() do
		local pivot = other ~= player and other.Character and other.Character:GetPivot()
		if pivot then
			table.insert(others, { player = other, position = pivot.Position })
		end
	end
	local mine = player.Character and player.Character:GetPivot().Position
	local best = mine and Rules.nearest(mine, others, 30)
	if best then
		remotes.TradeAsk:FireServer(best.UserId)
	end
end)

-- Odds UI (#93): the egg's odds with this player's luck, updated live. Restricted players
-- (EggRestricted) can't hatch a paid egg: they buy a chosen pet directly instead.
local odds = section(shop, 2)
local function refreshOdds()
	local shown = currentEgg()
	local pool = Rules.eggPool(Config, shown.id)
	local collection = Collectibles.new(pool)
	egg.Text = `{shown.name} {Rules.abbreviate(shown.cost)}`
	for _, child in odds:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local luck = player:GetAttribute("Luck") or 1
	make(
		"TextLabel",
		{ Size = UDim2.new(1, 0, 0, 44), TextScaled = true, Text = `{shown.name} odds` },
		odds
	)
	for _, row in Odds.rows(Odds.weights(pool.rarities, luck)) do
		make(
			"TextLabel",
			{ Size = UDim2.new(1, 0, 0, 32), TextScaled = true, Text = row.text },
			odds
		)
	end
	local rarer = Rules.pityPool(Config, shown.id).rarities[1] -- the egg's next rarity up
	local left = player:GetAttribute(`EggPity_{shown.id}`)
	if rarer and left then -- the pity meter: bad luck still moves this toward a rarer pet
		local meter = make("TextLabel", { Size = UDim2.new(1, 0, 0, 32), TextScaled = true }, odds)
		meter.Text = string.format(Rules.PITY_TEXT, rarer.name, left)
	end
	for _, pet in pool.collectibles do
		local price = RandomPolicy.directPrice(collection, pet.id, shown.cost) :: number
		local entry = make("TextButton", { Size = UDim2.new(1, 0, 0, 44), TextScaled = true }, odds)
		entry.Text = `Buy {pet.name} {Rules.abbreviate(price)}`
		entry.Activated:Connect(function()
			remotes.BuyPet:FireServer(pet.id)
		end)
	end
	egg.Visible = player:GetAttribute("EggRestricted") ~= true
end
player:GetAttributeChangedSignal("Luck"):Connect(refreshOdds)
player:GetAttributeChangedSignal("EggRestricted"):Connect(refreshOdds)
for _, zone in Config.zones do -- a newly bought zone may sell a new egg, with its own meter
	player:GetAttributeChangedSignal(`Zone_{zone.id}`):Connect(refreshOdds)
	player:GetAttributeChangedSignal(`EggPity_{zone.id}`):Connect(refreshOdds)
end
refreshEgg = refreshOdds
refreshOdds()

-- Leaderboard panel (#324): one tab per configured board, served by the server's
-- guarded LeaderboardRequest remote; opens by touch or the device action binding.
if Config.leaderboards and #Config.leaderboards > 0 then
	local boards = {}
	for _, def in Config.leaderboards do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	local host = { gui = gui, cas = ContextActionService, menu = true }
	local leaders = LeaderboardPanel.mount(remotes, { boards = boards }, host)
	roots.board = hosted(leaders.root)
	button(LeaderboardPanel.STRINGS.open, settingsRows, leaders.toggle)
end

-- The pet index under the pets (silhouettes, completion and set bonus).
local board = section(petsPanel, 3)
local held = {}
local function refreshPanel()
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, set in StatusScreens.index(Rules.sets(Config), Rules.owned(held)) do
		local names = {}
		for _, entry in set.entries do
			table.insert(names, entry.text)
		end
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 32),
			TextScaled = true,
			Text = `{set.name} {set.count} ({set.percent}%) {set.bonus}`,
		}, board)
		make(
			"TextLabel",
			{ Size = UDim2.new(1, 0, 0, 32), TextScaled = true, Text = table.concat(names, ", ") },
			board
		)
	end
end
remotes.InventorySync.OnClientEvent:Connect(function(synced)
	held = synced or {}
	refreshPanel()
end)
refreshPanel()

-- Gust Hour (timed event): a notice with a live countdown on the server's clock while it runs.
task.spawn(function()
	while true do
		local now = math.floor(workspace:GetServerTimeNow())
		note("gust", if Rules.gust(now) then Rules.gustBanner(Config, now) else nil, "#ffcd46")
		task.wait(1)
	end
end)

-- Join notice for the return hooks (server-granted): offline earnings.
remotes.Hooks.OnClientEvent:Connect(function(_kind: string, amount: number)
	local text =
		string.format(Rules.HOOK_TEXT.away, Rules.abbreviate(amount), Config.train.currency)
	note("away", text, nil, 6)
end)

-- Top-bar menus (#585, #722): the only menu buttons, each icon counting what is new (Cues
-- dots); opening one clears its count and closes any other panel. TopbarPlus (vendored,
-- MPL-2.0) draws the icons, gamepad-selectable. Pets owned at join count as seen.
local cueState, cues, known = Cues.new(), {}, {}
-- Daily streak and live events: StreakSync in, ClaimStreak out (#335); the Daily icon opens it.
roots.daily, roots.settings = hosted(streakPanel.root), hosted(access.root)
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
local TopbarPlus: any = require(ReplicatedStorage.Vendor.TopbarPlus)
local topbar = Topbar.mount(
	TopbarPlus,
	{
		{
			id = "menu:shop",
			label = Rules.MENU_TEXT.shop,
			open = function()
				Panels.toggle(roots, "shop")
			end,
		},
		{
			id = "menu:index",
			label = Rules.MENU_TEXT.index,
			open = function()
				Panels.toggle(roots, "pets")
			end,
		},
		{
			id = "menu:daily",
			label = Rules.MENU_TEXT.daily,
			open = function()
				Panels.toggle(roots, "daily")
			end,
		},
		{
			id = "menu:settings",
			label = Rules.MENU_TEXT.settings,
			open = function()
				Panels.toggle(roots, "settings")
			end,
		},
	},
	cueState,
	function()
		return cues
	end
)
-- Shop and Index by key and pad too (the press only); their icons are the touch buttons.
for menu, root in { shop = "shop", index = "pets" } do
	local key, pad = table.unpack(Rules.MENU_KEYS[menu])
	Actions.bind(ContextActionService, `Menu_{menu}`, {
		title = Rules.MENU_TEXT[menu],
		keyboard = { (Enum.KeyCode :: any)[key] },
		gamepad = { (Enum.KeyCode :: any)[pad] },
		menu = true,
	}, function(state)
		if state == Enum.UserInputState.Begin then
			Panels.toggle(roots, root)
		end
	end)
end
local joined = false
remotes.InventorySync.OnClientEvent:Connect(function(synced)
	for id in Rules.owned(synced) do
		if not known[id] then
			known[id] = true
			local cue = Cues.dot(`index:{id}`, "menu:index")
			table.insert(cues, cue)
			if not joined then
				Cues.act(cueState, cue.id)
			end
		end
	end
	joined = true
	topbar.sync()
end)
-- A waiting claim is a badge on the Daily icon until opened, plus a short notice; never a
-- panel over play.
remotes.StreakSync.OnClientEvent:Connect(function(view)
	if view.ready then
		table.insert(cues, Cues.dot(`daily:{view.day}`, "menu:daily"))
		topbar.sync()
		local claim = StreakPanel.lines(view, StreakPanel.STRINGS).claim
		note("daily", `{Rules.MENU_TEXT.daily}: {claim}`, nil, 6)
	end
end)

Fit.apply(OnboardingHint.mount(gui, player), Slots.hint) -- server-driven first-minute hints
gui.Parent = player:WaitForChild("PlayerGui")
