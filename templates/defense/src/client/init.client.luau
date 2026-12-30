-- Tower defence client: mobile-first HUD and a local view of the server's match. Draws the
-- path, build spots and enemies from MatchSync snapshots; taps send intents only.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Collectibles = require(ReplicatedStorage.Framework.Collectibles)
local Config = require(ReplicatedStorage.Defense.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local Feel = require(ReplicatedStorage.Defense.Feel)
local Goals = require(ReplicatedStorage.Defense.Goals)
local Meta = require(ReplicatedStorage.Defense.Meta)
local Odds = require(ReplicatedStorage.Framework.Odds)
local Panels = require(ReplicatedStorage.Framework.Panels)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local RandomPolicy = require(ReplicatedStorage.Framework.RandomPolicy)
local Style = require(ReplicatedStorage.Framework.Style)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Ui = require(ReplicatedStorage.Framework.Ui)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)
local Rules = require(ReplicatedStorage.Defense.Rules)
local Slots = require(ReplicatedStorage.Defense.Slots)
local Trade = require(ReplicatedStorage.Defense.Trade)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local me = tostring(player.UserId)
local style = Style.forAudience(Config.style, Config.audience)
-- The #778 look: every HUD node is built from the spec palette's theme via Ui primitives.
-- A fresh Palette literal (secondary optional): the strict checker rejects Config's sealed
-- two-field table where a Palette is expected.
local palette: Theme.Palette = { primary = Config.theme.primary, accent = Config.theme.accent }
-- The player's Accessibility settings (synced below); Ui reads reducedMotion live (#778).
local settings = Accessibility.defaults()
local env = {
	rbx = {
		Instance = Instance,
		UDim2 = UDim2,
		UDim = UDim,
		Color3 = Color3,
		Enum = Enum,
		TweenInfo = TweenInfo,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
	},
	theme = Theme.fromSpec(palette, style),
	tweens = game:GetService("TweenService"),
	reducedMotion = function()
		return settings.reducedMotion
	end,
}

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "DefenseUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#342).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
local accessibility = AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true })
-- Daily streak (Coins) and live events: StreakSync in, ClaimStreak out (#337).
remotes:WaitForChild("StreakSync")
local streak = StreakPanel.mount(remotes, nil, { gui = gui, menu = true })

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boards: any = nil
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local defs = {}
	for _, def in boardDefs do
		table.insert(defs, { id = def.id, title = def.stat })
	end
	boards = LeaderboardPanel.mount(
		remotes,
		{ boards = defs },
		{ gui = gui, cas = ContextActionService, menu = true }
	)
end

-- Text takes its font and outline from the spec's style (Style presets, #208).
local function make(className: string, props: { [string]: any }, parent: Instance): any
	local instance = Instance.new(className)
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		Ui.ink(env, instance, "body")
	end
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function button(text: string, slot: any, onClick: () -> (), i: number?): TextButton
	local wrap, b = Ui.button(env, { text = text, onTap = onClick })
	Fit.apply(wrap, slot, i)
	wrap.Parent = gui
	b.TextScaled = true
	make("UISizeConstraint", { MinSize = Vector2.new(56, 44) }, wrap) -- touch-target minimum
	return b
end

local status = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.4,
	Text = "Pick a difficulty",
}, gui)
Fit.apply(status, Slots.status)

-- Next goal (under 2 minutes) and the longer goal, from the synced profile, Coins and match.
local goals = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.6,
}, gui)
Fit.apply(goals, Slots.goals)
make("UITextSizeConstraint", { MinTextSize = 14 }, goals)
local profile = { units = {}, loadout = {}, dry = 0 }
local snapshot: any = { wave = 0, lives = 0, cash = {}, towers = {}, enemies = {} }
local function showGoals()
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild(Config.levels.currency) :: any
	local boost = ReplicatedStorage:GetAttribute("EventBoost")
	goals.Text = Goals.hud(Config, profile, if coins then coins.Value else 0, snapshot, boost)
end
ReplicatedStorage:GetAttributeChangedSignal("EventBoost"):Connect(showGoals)
task.spawn(function()
	local coins = player:WaitForChild("leaderstats"):WaitForChild(Config.levels.currency)
	coins.Changed:Connect(showGoals)
	showGoals()
end)

-- Tappable build spots, drawn locally (the server builds the ground, path and scenery).
local world = make("Folder", { Name = "DefenseMap" }, workspace)

local selected = 1 -- index into the unit list
local units = Config.collection.collectibles
local function act(spot: number)
	local action = Rules.spotAction(Config, snapshot, me, spot, units[selected].id)
	if action.kind == "place" then
		remotes.Place:FireServer(units[selected].id, spot)
	elseif action.kind == "upgrade" then
		remotes.Upgrade:FireServer(action.uid)
	end
end
local spotLabels, pads = {}, {}
for spot, position in Config.map.spots do
	local pad = make("Part", {
		Anchored = true,
		Size = Vector3.new(6, 1, 6),
		Position = Vector3.new(position[1], 0.5, position[2]),
	}, world)
	make("ClickDetector", {}, pad).MouseClick:Connect(function()
		act(spot)
	end)
	local billboard = make(
		"BillboardGui",
		{ Size = UDim2.fromOffset(160, 44), StudsOffset = Vector3.new(0, 4, 0) },
		pad
	)
	spotLabels[spot] =
		make("TextLabel", { Size = UDim2.fromScale(1, 1), TextScaled = true }, billboard)
	pads[spot] = pad
end

-- Game feel for each server-confirmed change (Feel.events): towers placed and upgraded on
-- their pad, a cash pop on every cleared wave (a wow on boss waves), a wobble on a leak.
local function feel(before: any, after: any)
	for _, event in Feel.events(Config, before, after, me) do
		local opts = {
			at = event.spot and pads[event.spot],
			amount = event.amount,
			target = status,
			settings = settings,
		}
		if event.action == "Place" then
			Feedback.play(gui, "Place", event.kind, opts)
		elseif event.action == "Upgrade" then
			Feedback.play(gui, "Upgrade", event.kind, opts)
		elseif event.action == "WaveCleared" then
			Feedback.play(gui, "WaveCleared", event.kind, opts)
		else
			Feedback.play(gui, "Leak", event.kind, opts)
		end
	end
end

-- Enemies as plain parts moved to their server-reported progress along the path.
local enemyParts: { [string]: Part } = {}
remotes.MatchSync.OnClientEvent:Connect(function(next)
	feel(snapshot, next)
	snapshot = next
	status.Text = Rules.status(snapshot, me)
	showGoals()
	for spot in Config.map.spots do
		spotLabels[spot].Text =
			Rules.spotAction(Config, snapshot, me, spot, units[selected].id).label
	end
	for uid, part in enemyParts do
		if not snapshot.enemies[uid] or snapshot.result then
			part:Destroy()
			enemyParts[uid] = nil
		end
	end
	for uid, enemy in snapshot.enemies do
		local part = enemyParts[uid]
			or make(
				"Part",
				{ Anchored = true, CanCollide = false, Size = Vector3.new(2, 2, 2) },
				world
			)
		enemyParts[uid] = part
		local x, z = Rules.pointAt(Config.map.path, enemy.progress)
		part.Position = Vector3.new(x, 1.5, z)
		part.Transparency = 0.6 * (1 - enemy.health / enemy.maxHealth)
	end
end)

-- Thumb-zone actions: difficulties to start a match, next wave, and which unit to place.
for i, difficulty in Config.difficulties do
	button(difficulty.name, Slots.difficulty, function()
		remotes.StartMatch:FireServer(difficulty.id)
	end, i)
end
button("Next wave", Slots.nextwave, function()
	remotes.StartWave:FireServer()
end)
local unitButton
unitButton = button(units[selected].name, Slots.unit, function()
	selected = selected % #units + 1
	unitButton.Text = units[selected].name
end)

-- Lobby: the summon's published odds (Odds UI), Summon (hidden for restricted players), and
-- per unit a direct buy at its average summon cost, a level-up and a loadout toggle.
local collection = Collectibles.new(Config.collection)
local lobby = make("ScrollingFrame", {
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	BackgroundTransparency = 0.5,
	Visible = false,
}, gui)
Fit.apply(lobby, Slots.lobby)
make("UIListLayout", { Padding = UDim.new(0, 4) }, lobby)
local function row(className: string, text: string, onClick: (() -> ())?)
	local entry =
		make(className, { Size = UDim2.new(1, 0, 0, 44), TextScaled = true, Text = text }, lobby)
	if onClick then
		entry.Activated:Connect(onClick)
	end
end
local trade: any = nil -- the server's view of an open trade (Trade.view), or nil
local function refreshLobby()
	for _, child in lobby:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if trade then -- an open trade: offer or take back owned units, see theirs, confirm
		local tick = if trade.confirmed[2] then "✓ " else ""
		row("TextLabel", `{tick}Their offer: {table.concat(trade.theirs, ", ")}`)
		for id, level in profile.units do
			local verb = if table.find(trade.mine, id) then "Take back" else "Offer"
			row("TextButton", `{verb} {Rules.byId(units, id).name} Lv {level}`, function()
				remotes.TradeOffer:FireServer(Trade.toggle(trade.mine, id))
			end)
		end
		local confirmText = if trade.confirmed[1] then "Confirmed ✓" else "Confirm trade"
		row("TextButton", confirmText, function()
			remotes.TradeConfirm:FireServer()
		end)
		row("TextButton", "Cancel trade", function()
			remotes.TradeCancel:FireServer()
		end)
		return
	end
	row("TextLabel", `Summon odds ({Config.summon.cost} {Config.summon.currency})`)
	for _, odds in Odds.rows(Odds.weights(Config.collection.rarities, 1)) do
		row("TextLabel", odds.text)
	end
	local pity = Meta.pityText(Config, profile.dry or 0)
	if pity then
		row("TextLabel", pity)
	end
	if player:GetAttribute("SummonRestricted") ~= true then
		row("TextButton", "Summon", function()
			remotes.Summon:FireServer()
		end)
	end
	for _, unit in units do
		local level = profile.units[unit.id]
		local price = RandomPolicy.directPrice(collection, unit.id, Config.summon.cost) :: number
		row("TextButton", `Buy {unit.name} {price} {Config.summon.currency}`, function()
			remotes.BuyUnit:FireServer(unit.id)
		end)
		if level then
			row(
				"TextButton",
				`Level {level}: up for {Meta.levelCost(Config, level)} Coins`,
				function()
					remotes.LevelUp:FireServer(unit.id)
				end
			)
			if level == Config.levels.max and Config.levels.ascend then
				local cost = Meta.ascendCost(Config)
				local gain = math.floor(Config.levels.ascend * 100)
				row("TextButton", `Ascend for {cost} Coins: +{gain}% Coins for good`, function()
					remotes.Ascend:FireServer(unit.id)
				end)
			end
			local equipped = table.find(profile.loadout, unit.id) ~= nil
			row(
				"TextButton",
				if equipped then "In loadout (tap to remove)" else "Add to loadout",
				function()
					local nextLoadout = table.clone(profile.loadout)
					if equipped then
						table.remove(nextLoadout, table.find(nextLoadout, unit.id))
					else
						table.insert(nextLoadout, unit.id)
					end
					remotes.SetLoadout:FireServer(nextLoadout)
				end
			)
		end
	end
end
remotes.ProfileSync.OnClientEvent:Connect(function(next)
	profile = next
	refreshLobby()
	showGoals()
end)
remotes.TradeSync.OnClientEvent:Connect(function(view)
	trade = view
	refreshLobby()
end)
player:GetAttributeChangedSignal("SummonRestricted"):Connect(refreshLobby)
-- Trade asks the nearest other player (30 studs); it opens once they tap Trade on you too.
button("Trade", Slots.trade, function()
	local mine = player.Character and player.Character:GetPivot().Position
	local best, bestDistance = nil, 30
	for _, other in Players:GetPlayers() do
		local pivot = other ~= player and other.Character and other.Character:GetPivot()
		local distance = mine and pivot and (pivot.Position - mine).Magnitude
		if distance and distance <= bestDistance then
			best, bestDistance = other, distance
		end
	end
	if best then
		remotes.TradeAsk:FireServer(best.UserId)
	end
end)
refreshLobby()
showGoals()

-- Other players' Rare-or-better summons, toasted for a few seconds in their rarity colour.
local toast = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.6,
	Visible = false,
}, gui)
Fit.apply(toast, Slots.toast)
make("UITextSizeConstraint", { MinTextSize = 14 }, toast)
local shown = 0
remotes:WaitForChild("RewardToast").OnClientEvent:Connect(function(pull)
	if pull.player ~= player.DisplayName then
		shown += 1
		local mine = shown
		toast.Text = RewardFx.toastText(pull.player, pull.item, pull.rarity)
		toast.TextColor3 =
			Color3.fromHex(RewardFx.rarityColour(Config.collection.rarities, pull.rarity))
		toast.Visible = true
		task.delay(4, function()
			toast.Visible = mine ~= shown and toast.Visible -- a newer toast keeps its own timer
		end)
	end
end)

-- The menu column (#729): every panel starts closed and Panels.exclusive keeps at most one
-- open, however it opened (menu button, key or gamepad binding).
local roots: { [string]: any } =
	{ units = lobby, daily = streak.root, settings = accessibility.root }
if boards then
	roots.boards = boards.root
end
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
local menu = {
	{ "Units", "units" },
	{ "Daily", "daily" },
	{ "Settings", "settings" },
}
if boards then
	table.insert(menu, 3, { "Boards", "boards" })
end
local dailyButton
for i, entry in menu do
	local made = button(entry[1], Slots.menu, function()
		Panels.toggle(roots, entry[2])
	end, i)
	if entry[2] == "daily" then
		dailyButton = made
	end
end
-- A waiting claim dots the Daily button instead of opening a blocking panel.
remotes:WaitForChild("StreakSync").OnClientEvent:Connect(function(view)
	if dailyButton then
		dailyButton.Text = if view.ready then "Daily •" else "Daily"
	end
end)

OnboardingHint.mount(gui, player, 0.68) -- first-minute hints, clear of the lobby panel
gui.Parent = player:WaitForChild("PlayerGui")
