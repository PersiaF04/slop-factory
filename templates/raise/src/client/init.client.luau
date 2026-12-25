-- Raise client: mobile-first HUD. Coins, the creature's form and growth, a bar per care
-- stat, shop item buttons and pass/product buttons. Every item also has a key (1, 2, 3)
-- and a gamepad button (X, Y, B). Display only: the server owns stats, growth and coins.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Raise.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Rules = require(ReplicatedStorage.Raise.Rules)
local Style = require(ReplicatedStorage.Framework.Style)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local remotes = ReplicatedStorage:WaitForChild("RaiseRemotes")
local player = Players.LocalPlayer
local accent = Color3.fromHex(Config.theme.accent)
local primary = Color3.fromHex(Config.theme.primary)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RaiseUI", false
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340).
remotes:WaitForChild("SetAccessibility")
local settings = Accessibility.defaults()
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
AccessibilityPanel.mount(remotes, nil, { gui = gui })
-- Daily coin streak and live events: StreakSync in, ClaimStreak out (#336).
remotes:WaitForChild("StreakSync")
StreakPanel.mount(remotes, nil, { gui = gui })

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	LeaderboardPanel.mount(remotes, { boards = boards }, { gui = gui, cas = ContextActionService })
end
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for key, value in props do
		(o :: any)[key] = value
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		(o :: any).Font = (Enum.Font :: any)[style.font]
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
			style.outline, Enum.ApplyStrokeMode.Border, o
	end
	o.Parent = parent
	return o
end

local function button(text: string, position: UDim2, onTap: () -> ()): TextButton
	local b = make("TextButton", gui, {
		Text = text,
		TextScaled = true,
		BackgroundColor3 = accent,
		Size = UDim2.fromScale(0.2, 0.08),
		Position = position,
	})
	make("UICorner", b, {})
	make("UISizeConstraint", b, { MinSize = Vector2.new(56, 44) }) -- touch target
	b.Activated:Connect(function()
		Feedback.play(gui, "Tap", "tap", { target = b, settings = settings })
		onTap()
	end)
	return b
end

local header = make("TextLabel", gui, {
	TextScaled = true,
	Size = UDim2.fromScale(0.5, 0.06),
	Position = UDim2.fromScale(0.25, 0.02),
})
local growth = make("TextLabel", gui, {
	TextScaled = true,
	Size = UDim2.fromScale(0.5, 0.04),
	Position = UDim2.fromScale(0.25, 0.09),
})

-- The two goals (#295): the next care action and the next form or the release.
local goals = make("TextLabel", gui, {
	TextScaled = true,
	Size = UDim2.fromScale(0.5, 0.04),
	Position = UDim2.fromScale(0.25, 0.14),
})

-- One bar per care stat, stacked on the left.
local bars = {}
local index = 0
for stat in Config.care.decay do
	local back = make("Frame", gui, {
		Size = UDim2.fromScale(0.25, 0.045),
		Position = UDim2.fromScale(0.02, 0.2 + index * 0.06),
	})
	local fill = make("Frame", back, { BackgroundColor3 = primary, Size = UDim2.fromScale(1, 1) })
	local text = make("TextLabel", back, {
		Text = stat,
		TextScaled = true,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})
	bars[stat] = { fill = fill, text = text }
	index += 1
end

-- Shop items along the bottom, each with a key and gamepad shortcut.
local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local pads = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB }
for i, item in Config.items do
	local function buy()
		remotes.Care:FireServer(item.id)
	end
	button(
		`{item.name} {item.cost} (+{item.amount} {item.stat}) [{i}]`,
		UDim2.fromScale(0.02 + (i - 1) * 0.22, 0.88),
		buy
	)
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
for i, item in store do
	button(item.name, UDim2.fromScale(0.78, 0.2 + (i - 1) * 0.1), function()
		if item.perk then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end)
end

-- Dress-up below the store: each accessory shows its price until owned, then wears it.
local wardrobe = {}
for i, accessory in Config.accessories do
	wardrobe[accessory.id] = button(
		"",
		UDim2.fromScale(0.78, 0.2 + (#store + i - 1) * 0.1),
		function()
			remotes.Dress:FireServer(accessory.id)
		end
	)
end

-- The prestige: shown once the creature has evolved.
local releaseButton = button(Config.lineage.name, UDim2.fromScale(0.3, 0.8), function()
	remotes.Release:FireServer()
end)
releaseButton.Size, releaseButton.Visible = UDim2.fromScale(0.4, 0.07), false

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
	local together = if view.friends > 0
		then ` · Friends +{view.friends}%`
		elseif social then ` · Friends +{math.floor(social.perFriend * 100)}% each`
		else ""
	local weekend = if view.event > 0 then ` · Weekend +{view.event}%` else ""
	goals.Text = `{view.goal} · {view.longGoal}{together}{weekend}`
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
OnboardingHint.mount(gui, player, 0.72) -- first-minute hints, clear of bars and buttons
gui.Parent = player:WaitForChild("PlayerGui")
