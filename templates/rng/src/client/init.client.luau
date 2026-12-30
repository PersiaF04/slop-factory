-- Rng client: mobile-first HUD. A big Roll button and the Auto Roll switch (both also bound
-- through device/Actions: R / T on keyboard, X / Y on gamepad), the odds board as "1 in N" at the player's live luck, pity progress, the
-- collection index (tap a rolled wisp to equip it) and store buttons. Display only: the
-- server owns rolls, luck, pity and the index.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Framework = ReplicatedStorage.Framework
local Accessibility = require(Framework.Accessibility)
local AccessibilityPanel = require(Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Rng.Config)
local Actions = require(Framework.device.Actions)
local Feedback = require(Framework.Feedback)
local Fit = require(Framework.device.Fit)
local Layout = require(Framework.device.Layout)
local LeaderboardPanel = require(Framework.LeaderboardPanel)
local OnboardingHint = require(Framework.OnboardingHint)
local Panels = require(Framework.Panels)
local Odds = require(Framework.Odds)
local Rules = require(ReplicatedStorage.Rng.Rules)
local Style = require(Framework.Style)
local Theme = require(Framework.Theme)
local Ui = require(Framework.Ui)
local Slots = require(ReplicatedStorage.Rng.Slots)
local StreakPanel = require(Framework.StreakPanel)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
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
gui.Name, gui.ResetOnSpawn = "RngUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

-- Accessibility settings panel on the shared remotes (#342).
-- Syncs update `settings`, which Feedback plays honour (reduced motion, low end).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
-- One panel at a time (#734): opening one closes every other, so panels never overlap.
local panels: { [string]: any } = {}
panels.settings = AccessibilityPanel.mount(remotes, nil, { gui = gui }).root
-- Daily free-potion streak and live events: StreakSync in, ClaimStreak out (#336).
remotes:WaitForChild("StreakSync")
local streak = StreakPanel.mount(remotes, nil, { gui = gui })
panels.streak = streak.root
-- Daily rewards are a badge on the Daily button, never a blocking panel (#734): the
-- panel's join auto-open is closed again and the ready claim badges the button instead.
-- A tap on the button (MouseButton1Down runs before Activated's toggle) is the player's own open.
local streakByHand = false
streak.open.MouseButton1Down:Connect(function()
	streakByHand = true
end)
streak.root:GetPropertyChangedSignal("Visible"):Connect(function()
	if streak.root.Visible and not streakByHand then
		streak.root.Visible = false
		streak.open.Text = streak.claim.Text
	elseif not streak.root.Visible then
		streakByHand = false
	end
end)

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	panels.boards = LeaderboardPanel.mount(
		remotes,
		{ boards = boards },
		{ gui = gui, cas = ContextActionService }
	).root
end
Panels.exclusive(panels, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)

local function label(props: { [string]: any }, slot: any?, i: number?): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled, l.Font = true, (Enum.Font :: any)[style.font]
	for key, value in props do
		if key ~= "ClassName" then
			(l :: any)[key] = value
		end
	end
	if slot then
		Fit.apply(l, slot, i)
	end
	l.Parent = props.Parent or gui
	if l:IsA("TextLabel") or l:IsA("TextButton") then
		Ui.ink(env, l, "body")
	end
	local text = Instance.new("UITextSizeConstraint")
	text.MinTextSize, text.Parent = Layout.MIN_TEXT, l
	return l
end

local function button(props: { [string]: any }, onTap: () -> (), slot: any?, i: number?): any
	local wrap, b = Ui.button(env, { text = props.Text or "", icon = props.icon, onTap = onTap })
	for key, value in props do
		if key == "Size" or key == "Position" or key == "AnchorPoint" or key == "LayoutOrder" then
			(wrap :: any)[key] = value -- layout props land on the shadow wrap
		elseif key ~= "Text" and key ~= "icon" and key ~= "Parent" then
			(b :: any)[key] = value
		end
	end
	b.TextScaled = true
	if slot then
		Fit.apply(wrap, slot, i)
	end
	wrap.Parent = props.Parent or gui
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), wrap -- touch target (Layout.MIN_TOUCH)
	return b
end

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local banner = label({}, Slots.banner)
local status = label({}, Slots.status)
banner.Text = Rules.TEXT.prompt
-- The next goal (about 2 minutes away) over the longer one and the closest set bonus.
local goals = label({}, Slots.goals)

local function roll()
	remotes.Roll:FireServer()
end
button({
	Text = Rules.TEXT.roll,
	BackgroundColor3 = Color3.fromHex(Config.theme.primary),
}, roll, Slots.roll)
local function onPress(handler: () -> ()): (any) -> ()
	return function(state)
		if state == Enum.UserInputState.Begin then
			handler()
		end
	end
end
Actions.bind(ContextActionService, "Roll", {
	title = Rules.TEXT.roll,
	keyboard = { Enum.KeyCode.R },
	gamepad = { Enum.KeyCode.ButtonX },
}, onPress(roll))

local auto = false
local autoButton: any
local function toggleAuto()
	auto = not auto
	autoButton.Text = if auto then Rules.TEXT.on else Rules.TEXT.off
	ContextActionService:SetTitle("AutoRoll", autoButton.Text) -- the touch button too
	remotes.AutoRoll:FireServer(auto)
end
autoButton = button({ Text = Rules.TEXT.off }, toggleAuto, Slots.auto)
Actions.bind(ContextActionService, "AutoRoll", {
	title = Rules.TEXT.off,
	keyboard = { Enum.KeyCode.T },
	gamepad = { Enum.KeyCode.ButtonY },
}, onPress(toggleAuto))

local function list(slot: any): ScrollingFrame
	local frame = Instance.new("ScrollingFrame")
	Fit.apply(frame, slot)
	frame.AutomaticCanvasSize, frame.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
	frame.BackgroundTransparency, frame.Parent = 0.5, gui
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder, layout.Parent =
		UDim.new(0, 4), Enum.SortOrder.LayoutOrder, frame
	return frame
end
local board = list(Slots.board)
local shelf = list(Slots.shelf)

local store = table.clone(Config.monetization.passes)
for _, product in Config.monetization.products do
	table.insert(store, product)
end
for index, item in store do
	local isPotion = item.grant ~= nil and item.grant.action == "potion"
	local b = button({ Text = item.name }, function()
		if item.perk then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		elseif isPotion then
			remotes.BuyPotion:FireServer() -- the server checks the paid-random-items policy
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end, Slots.store, index)
	-- Potions change roll odds (#320): hidden unless the server says this player may buy one.
	if isPotion then
		local function show()
			b.Visible = player:GetAttribute("PotionRestricted") == false
		end
		player:GetAttributeChangedSignal("PotionRestricted"):Connect(show)
		show()
	end
end

local index: { [string]: number } = {}
local wisps: { [string]: any } = {} -- by id
for _, item in Config.collection.collectibles do
	wisps[item.id] = item
end
local function clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function render()
	local luck = player:GetAttribute("Luck") or 1
	local dry = player:GetAttribute("Dry") or 0
	status.Text = Rules.status(Config, luck, dry)
	goals.Text = Rules.goalLines(Config, index, dry)
	clear(board)
	-- Odds UI (#93, #320): "1 in N" and the exact percentages at the live, potion-boosted luck.
	local weights = Odds.weights(Config.collection.rarities, luck)
	for order, text in Rules.board(Odds.rows(weights), Rules.oneIn(weights)) do
		label({
			Text = text,
			Size = UDim2.new(1, 0, 0, 32),
			LayoutOrder = order,
			Parent = board,
		})
	end
	clear(shelf)
	local equipped = player:GetAttribute("Equipped")
	for order, item in Config.collection.collectibles do
		local count = index[item.id]
		button({
			Text = Rules.entry(item, count, equipped),
			Size = UDim2.new(1, 0, 0, 44),
			LayoutOrder = order,
			Parent = shelf,
		}, function()
			if count then
				remotes.Equip:FireServer(item.id)
			end
		end)
	end
end

-- Full-screen title card for rolls rare enough for the style (1% for anime, 0.1% classic).
local card = label({
	Visible = false,
	ZIndex = 5,
	BackgroundColor3 = Color3.fromHex(style.titleCard.background),
	TextColor3 = Color3.fromHex(Style.titleText(style)),
}, Slots.card)

remotes:WaitForChild("RollResult").OnClientEvent:Connect(function(id, next)
	local firstFind = index[id] == nil
	index = next
	local weights = Odds.weights(Config.collection.rarities, player:GetAttribute("Luck") or 1)
	for _, item in Config.collection.collectibles do
		if item.id == id then
			banner.Text = Rules.rolled(item)
			-- Every server-confirmed roll answers: wow, first-find pop, near-miss wobble or tap.
			local dry = player:GetAttribute("Dry") or 0
			local kind = Rules.rollFeel(Config, item.rarity, firstFind, dry) :: Feedback.Kind
			if kind == "fail" then -- the funny fail: the wisp deflates, the pity countdown shows
				banner.Text = Rules.nearMiss(Config, dry)
			end
			local amount = if firstFind then 1 else nil
			Feedback.play(
				gui,
				"Roll",
				kind,
				{ amount = amount, target = banner, settings = settings }
			)
			if Style.showsTitleCard(style, Rules.chance(weights, item.rarity)) then
				card.Text, card.Visible = Rules.rolled(item), true
				task.delay(style.titleCard.seconds, function()
					card.Visible = false
				end)
			end
		end
	end
	render()
end)
-- Another player's rare roll: a toast under the status line for a few seconds.
local toast = label({ Visible = false }, Slots.toast)
local shown = 0
remotes:WaitForChild("RareRoll").OnClientEvent:Connect(function(who, id)
	for _, item in Config.collection.collectibles do
		if item.id == id then
			shown += 1
			local mine = shown
			toast.Text, toast.Visible = Rules.announce(who, item), true
			task.delay(4, function()
				if mine == shown then -- a newer toast keeps its own timer
					toast.Visible = false
				end
			end)
		end
	end
end)
-- Today's streak gift, shown when a ClaimStreak tap pays it.
local function gift()
	local potions = player:GetAttribute("StreakGift") or 0
	if potions > 0 then
		banner.Text = Rules.streak(player:GetAttribute("Streak") or 1, potions)
	end
end
player:GetAttributeChangedSignal("StreakGift"):Connect(gift)
gift()
-- Overnight wisps: the free rolls the server made while the player was away, once per join.
local function away()
	local rolls = player:GetAttribute("AwayRolls") or 0
	local best = wisps[player:GetAttribute("AwayBest") or ""]
	if rolls > 0 and best then
		banner.Text = Rules.awayText(rolls, best)
		local kind = Rules.rollFeel(Config, best.rarity, false, 0) :: Feedback.Kind
		Feedback.play(gui, "Away", if kind == "tap" then "reward" else kind, {
			amount = rolls,
			target = banner,
			settings = settings,
		})
	end
end
player:GetAttributeChangedSignal("AwayBest"):Connect(away)
away()
for _, attribute in { "Luck", "Dry", "Equipped" } do
	player:GetAttributeChangedSignal(attribute):Connect(render)
end
render()
OnboardingHint.mount(gui, player, 0.5) -- first-minute hints, between the two lists
gui.Parent = player:WaitForChild("PlayerGui")
