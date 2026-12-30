-- Raise client: mobile-first HUD. Coins, the creature's form and growth, a bar per care
-- stat, shop item buttons and pass/product buttons. Every item also has a key (1, 2, 3)
-- and a gamepad button (X, Y, B). Display only: the server owns stats, growth and coins.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local Cues = require(ReplicatedStorage.Framework.Cues)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Raise.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local Rules = require(ReplicatedStorage.Raise.Rules)
local Slots = require(ReplicatedStorage.Raise.Slots)
local Style = require(ReplicatedStorage.Framework.Style)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Topbar = require(ReplicatedStorage.Framework.Topbar)
local Ui = require(ReplicatedStorage.Framework.Ui)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local remotes = ReplicatedStorage:WaitForChild("RaiseRemotes")
local primary = Color3.fromHex(Config.theme.primary)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RaiseUI", false
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)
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

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
-- Every panel opens from the HUD menu (#733): none draws its own button or opens by itself.
local menuPanels = { settings = AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true }) }
-- Daily coin streak and live events: StreakSync in, ClaimStreak out (#336).
remotes:WaitForChild("StreakSync")
menuPanels.daily = StreakPanel.mount(remotes, nil, { gui = gui, menu = true })

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	local host = { gui = gui, cas = ContextActionService, menu = true }
	menuPanels.boards =
		LeaderboardPanel.mount(remotes, { boards = boards, openPad = "ButtonL1" }, host)
end
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function make(
	class: string,
	parent: Instance,
	props: { [string]: any },
	slot: Fit.Slot?,
	i: number?
): any
	local o = Instance.new(class)
	if slot then
		Fit.apply(o, slot, i)
	end
	for key, value in props do
		(o :: any)[key] = value
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		Ui.ink(env, o, "body")
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize, limit.Parent = 14, o -- readable on phones
	end
	o.Parent = parent
	return o
end

local function wire(b: TextButton, onTap: () -> ()): TextButton
	make("UISizeConstraint", b, { MinSize = Vector2.new(56, 44) }) -- touch target
	b.Activated:Connect(function()
		Feedback.play(gui, "Tap", "tap", { target = b, settings = settings })
		onTap()
	end)
	return b
end
local function button(text: string, slot: Fit.Slot, i: number, onTap: () -> ()): TextButton
	local wrap, b = Ui.button(env, { text = text })
	Fit.apply(wrap, slot, i)
	wrap.Parent = gui
	b.TextScaled = true
	return wire(b, onTap)
end

-- The shop and the wardrobe share the panel slot, one row per entry.
local function panel(name: string): Frame
	local frame = make("Frame", gui, { BackgroundColor3 = primary, Visible = false }, Slots.panel)
	make("UICorner", frame, {})
	make(
		"UIListLayout",
		frame,
		{ Padding = UDim.new(0.02, 0), SortOrder = Enum.SortOrder.LayoutOrder }
	)
	menuPanels[name] = {
		root = frame,
		toggle = function()
			frame.Visible = not frame.Visible
		end,
	}
	return frame
end
local function row(frame: Frame, i: number, text: string, onTap: () -> ()): TextButton
	local height = 1 / Slots.panel.rows - 0.02
	local _, b = Ui.button(env, { text = text })
	b.TextScaled, b.LayoutOrder, b.Size = true, i, UDim2.fromScale(1, height)
	b.Parent = frame
	return wire(b, onTap)
end

local header = make("TextLabel", gui, { TextScaled = true }, Slots.header)
local growth = make("TextLabel", gui, { TextScaled = true }, Slots.growth)

-- The two goals (#295): the next care action and the next form or the release.
local goals = make("TextLabel", gui, { TextScaled = true }, Slots.goals)

-- One bar per care stat, stacked on the left.
local bars = {}
local index = 0
for stat in Config.care.decay do
	index += 1
	local back = make("Frame", gui, {}, Slots.bars, index)
	local fill = make("Frame", back, { BackgroundColor3 = primary, Size = UDim2.fromScale(1, 1) })
	local text = make("TextLabel", back, {
		Text = stat,
		TextScaled = true,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	bars[stat] = { fill = fill, text = text }
end

-- Shop items along the bottom, each with a key and gamepad shortcut.
local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
-- The B button stays free: TopbarPlus clears its icon focus with it (Devin Review on #771).
local pads = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonR1 }
for i, item in Config.items do
	local function buy()
		remotes.Care:FireServer(item.id)
	end
	button(`{item.name}\n{item.cost}\n+{item.amount} {item.stat}`, Slots.items, i, buy)
	ContextActionService:BindAction(`Raise{item.id}`, function(_, state)
		if state == Enum.UserInputState.Begin then
			buy()
		end
		return Enum.ContextActionResult.Sink
	end, false, keys[i], pads[i])
end

local store = table.clone(Config.monetization.passes)
for _, product in Config.monetization.products do
	table.insert(store, product)
end
local shop = panel("shop")
for i, item in store do
	row(shop, i, item.name, function()
		if item.perk then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end)
end

-- Dress-up: each accessory shows its price until owned, then wears it.
local wardrobe, closet = {}, panel("wardrobe")
for i, accessory in Config.accessories do
	wardrobe[accessory.id] = row(closet, i, "", function()
		remotes.Dress:FireServer(accessory.id)
	end)
end

-- The prestige: shown once the creature has evolved.
local releaseButton = button(Config.lineage.name, Slots.release, 1, function()
	remotes.Release:FireServer()
end)
releaseButton.Visible = false

-- The menu: one top-bar icon per panel (TopbarPlus, vendored, MPL-2.0; gamepad-selectable
-- and clear of the HUD), every panel closed until tapped, at most one open.
local roots, menus = {}, {}
for _, name in Rules.MENU_ORDER do
	local entry = menuPanels[name]
	if entry then
		roots[name] = entry.root
		entry.root.ZIndex = 2 -- an open panel draws over the HUD it shares the gui with
		table.insert(menus, { id = `menu:{name}`, label = Rules.MENU[name], open = entry.toggle })
	end
end
Panels.exclusive(roots, function(root, changed)
	root:GetPropertyChangedSignal("Visible"):Connect(changed)
end)
local cueState, cues = Cues.new(), {}
local topbar = Topbar.mount(
	require(ReplicatedStorage.Vendor.TopbarPlus),
	menus,
	cueState,
	function()
		return cues
	end
)
-- A waiting daily reward is a dot on the Daily icon, never a panel that opens by itself.
remotes.StreakSync.OnClientEvent:Connect(function(streak)
	local today = workspace:GetServerTimeNow() // 86400
	cues = if streak.ready then { Cues.dot(`daily:{today}`, "menu:daily") } else {}
	topbar.sync()
end)

local view: any = nil
local function render()
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.coins)
	local coins = `{Config.coins}: {balance and balance.Value or 0}`
	header.Text = if view then `{view.formName} · {coins} · Streak {view.streak}` else coins
	if not view then
		return
	end
	growth.Text = Rules.growthLabel(view)
	local social = Config.social and Config.social.friendBonus
	local bonuses = {}
	if view.friends > 0 then
		table.insert(bonuses, `Friends +{view.friends}%`)
	elseif social then
		table.insert(bonuses, `Friends +{math.floor(social.perFriend * 100)}% each`)
	end
	if view.event > 0 then
		table.insert(bonuses, `Weekend +{view.event}%`)
	end
	local lines = { view.goal, view.longGoal, table.concat(bonuses, " · ") }
	goals.Text = table.concat(lines, "\n")
	releaseButton.Visible = view.canRelease
	for _, accessory in Config.accessories do
		local owned = view.wardrobe and view.wardrobe[accessory.id]
		local mark = if view.wearing == accessory.id then " *" else ""
		wardrobe[accessory.id].Text = if owned
			then `{accessory.name}{mark}`
			else `{accessory.name} {accessory.cost}`
	end
	for stat, bar in bars do
		local value = view.stats[stat] or 0
		bar.fill.Size = UDim2.fromScale(value / Config.care.max, 1)
		bar.text.Text = `{stat} {math.floor(value)}`
	end
end

-- Game feel (#295): every server-confirmed change answers with Feedback.
remotes:WaitForChild("CreatureSync").OnClientEvent:Connect(function(next)
	local moments = Rules.moments(Config, view, next)
	view = next
	render()
	if moments.care then
		Feedback.play(gui, "Care", "reward", { amount = moments.care, settings = settings })
	end
	if moments.evolve then
		Feedback.play(gui, "Evolve", "wow", { target = header, settings = settings })
	end
	if moments.release then
		Feedback.play(gui, "Release", "wow", { target = header, settings = settings })
	end
	if moments.dress then
		Feedback.play(gui, "Dress", "reward", { settings = settings })
	end
	if moments.neglect then
		Feedback.play(gui, "Neglect", "fail", { target = growth, settings = settings })
	end
end)
-- Big coin gains (the daily streak, the overnight share) pop their amount.
local balance = player:WaitForChild("leaderstats"):WaitForChild(Config.coins) :: IntValue
local last = balance.Value
balance.Changed:Connect(function(value)
	if value - last >= 10 then
		Feedback.play(gui, "Collect", "reward", { amount = value - last, settings = settings })
	end
	last = value
end)
task.spawn(function()
	while true do
		task.wait(1)
		render()
	end
end)
Fit.apply(OnboardingHint.mount(gui, player), Slots.hint) -- first-minute hints, under the bars
gui.Parent = player:WaitForChild("PlayerGui")
