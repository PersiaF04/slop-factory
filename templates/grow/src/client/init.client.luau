-- Grow client: mobile-first HUD. Coins, weather and crop readouts, the next and longer goal,
-- the seed shop, a bed grid (tap an empty bed to plant the picked seed, a grown one to
-- harvest), plot expansion, and pass and product buttons. Display only: the server owns stock, timers, rolls and coins.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Grow.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Goals = require(ReplicatedStorage.Grow.Goals)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Rules = require(ReplicatedStorage.Grow.Rules)
local Style = require(ReplicatedStorage.Framework.Style)
local remotes = ReplicatedStorage:WaitForChild("GrowRemotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "GrowUI", false
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)

-- Accessibility settings panel on the shared remotes (#340).
remotes:WaitForChild("SetAccessibility")
remotes:WaitForChild("AccessibilitySync")
AccessibilityPanel.mount(remotes, nil, { gui = gui })

local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled, l.Font = true, (Enum.Font :: any)[style.font]
	for key, value in props do
		if key ~= "ClassName" then
			(l :: any)[key] = value
		end
	end
	l.Parent = props.Parent or gui
	Instance.new("UICorner").Parent = l
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
		style.outline, Enum.ApplyStrokeMode.Border, l
	return l
end

local function button(props: { [string]: any }, onTap: () -> ()): any
	props.ClassName = "TextButton"
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromHex(Config.theme.accent)
	local b = label(props)
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), b -- touch target
	b.Activated:Connect(onTap)
	return b
end

local coins = label({ Size = UDim2.fromScale(0.4, 0.06), Position = UDim2.fromScale(0.3, 0.02) })
local status = label({ Size = UDim2.fromScale(0.5, 0.04), Position = UDim2.fromScale(0.25, 0.09) })
-- Next goal (under 2 minutes) and the longer goal, from the synced garden view.
local goals = label({ Size = UDim2.fromScale(0.5, 0.08), Position = UDim2.fromScale(0.25, 0.14) })
local minText = Instance.new("UITextSizeConstraint")
minText.MinTextSize, minText.Parent = 14, goals

-- Bed grid along the bottom; it scrolls once expansions and passes add beds.
local grid = Instance.new("ScrollingFrame")
grid.Size, grid.Position = UDim2.fromScale(0.62, 0.3), UDim2.fromScale(0.19, 0.68)
grid.AutomaticCanvasSize, grid.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
grid.BackgroundTransparency, grid.Parent = 0.5, gui
local layout = Instance.new("UIGridLayout")
layout.CellSize, layout.CellPadding = UDim2.new(0.31, 0, 0, 48), UDim2.fromOffset(6, 6)
layout.Parent = grid

local view: any = nil
local picked = Config.seeds[1].id
local shopButtons = {}

for index, seed in Config.seeds do
	shopButtons[seed.id] = button({
		Size = UDim2.fromScale(0.17, 0.07),
		Position = UDim2.fromScale(0.02, 0.2 + (index - 1) * 0.08),
	}, function()
		picked = seed.id
		remotes.BuySeed:FireServer(seed.id)
	end)
end
local expand = button({
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.81, 0.2),
}, function()
	remotes.Expand:FireServer()
end)
-- Daily streak: claim today's coins, or preview tomorrow's day and reward.
local dailyButton = button({
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.02, 0.12),
}, function()
	remotes.ClaimDaily:FireServer()
end)
-- Crop index: one line per seed, missing variants as silhouettes, opened from a button.
local indexPanel = Instance.new("ScrollingFrame")
indexPanel.Size, indexPanel.Position = UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.25, 0.24)
indexPanel.AutomaticCanvasSize, indexPanel.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
indexPanel.Visible, indexPanel.Parent = false, gui
local indexList = Instance.new("UIListLayout")
indexList.Padding, indexList.Parent = UDim.new(0, 4), indexPanel
local indexButton = button({
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.02, 0.04),
}, function()
	indexPanel.Visible = not indexPanel.Visible
end)
-- Pity meter under the seed shop: plain harvests build toward a sure mutation.
local pityLabel =
	label({ Size = UDim2.fromScale(0.17, 0.05), Position = UDim2.fromScale(0.02, 0.6) })
-- Visits: hop to the next player's garden, or back home.
local visiting: number? = nil
local function hosts(): { number }
	local ids = {}
	for _, other in Players:GetPlayers() do
		table.insert(ids, other.UserId)
	end
	return ids
end
local visitButton = button({
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.81, 0.04),
}, function()
	visiting = Rules.nextHost(hosts(), player.UserId, visiting)
	if visiting then
		remotes.Visit:FireServer(visiting)
	end
end)
button({
	Text = Goals.TEXT.home,
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.81, 0.12),
}, function()
	visiting = nil
	remotes.Visit:FireServer(player.UserId)
end)
-- Trading: ask the nearest player (40 studs); it opens once they ask you back. The panel lists
-- your crops to offer (up to Trade.SIZE), their offer, and confirm or cancel.
local Trade = require(ReplicatedStorage.Grow.Trade)
local trade: any = nil
local tradePanel = indexPanel:Clone()
tradePanel.Parent = gui
local function tradeRow(text: string, onTap: (() -> ())?)
	local props = { Text = text, Parent = tradePanel }
	local row = if onTap then button(props, onTap) else label(props)
	row.Size = UDim2.new(1, 0, 0, 44)
end
local function renderTrade()
	for _, child in tradePanel:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	tradePanel.Visible = trade ~= nil and view ~= nil
	if not tradePanel.Visible then
		return
	end
	tradeRow(Goals.TEXT.theirs:format(Goals.offer(Config, trade.theirs)))
	local held = {}
	for _, key in view.cropKeys do
		held[key] = (held[key] or 0) + 1
	end
	for key, count in held do
		tradeRow(Goals.TEXT.offerCrop:format(Goals.crop(Config, key), count), function()
			local offer = table.clone(trade.mine)
			if #offer < Trade.SIZE then
				table.insert(offer, key)
				remotes.TradeOffer:FireServer(offer)
			end
		end)
	end
	tradeRow(Goals.TEXT.clearOffer:format(Goals.offer(Config, trade.mine)), function()
		remotes.TradeOffer:FireServer({})
	end)
	tradeRow(if trade.confirmed[1] then Goals.TEXT.confirmed else Goals.TEXT.confirm, function()
		remotes.TradeConfirm:FireServer()
	end)
	tradeRow(Goals.TEXT.cancel, function()
		remotes.TradeCancel:FireServer()
	end)
end
remotes:WaitForChild("TradeSync").OnClientEvent:Connect(function(next)
	trade = next
	renderTrade()
end)
button({
	Text = Goals.TEXT.trade,
	Size = UDim2.fromScale(0.17, 0.07),
	Position = UDim2.fromScale(0.82, 0.9),
}, function()
	local mine = player.Character and player.Character:GetPivot().Position
	local best, bestDistance = nil, 40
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
local store = table.clone(Config.monetization.passes)
for _, product in Config.monetization.products do
	table.insert(store, product)
end
for index, item in store do
	button({
		Text = item.name,
		Size = UDim2.fromScale(0.17, 0.07),
		Position = UDim2.fromScale(0.81, 0.2 + index * 0.08),
	}, function()
		if item.perk then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end)
end

local function render()
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.coins)
	coins.Text = `{Config.coins}: {balance and balance.Value or 0}`
	if not view then
		return
	end
	local now = workspace:GetServerTimeNow()
	goals.Text = Goals.hud(Config, view, balance and balance.Value or 0, now)
	status.Text = `Crops: {view.crops} (sell at the stand)  Weather: {view.weather or "Clear"}`
	for _, seed in Config.seeds do
		local owned, stock = view.seeds[seed.id] or 0, view.shop.stock[seed.id] or 0
		local mark = if seed.id == picked then "> " else ""
		shopButtons[seed.id].Text = `{mark}{seed.name} {seed.cost} ({stock} left, have {owned})`
	end
	local host = Players:GetPlayerByUserId(Rules.nextHost(hosts(), player.UserId, visiting) or 0)
	visitButton.Text = if host then Goals.TEXT.visit:format(host.DisplayName) else Goals.TEXT.alone
	local streak = view.daily
	dailyButton.Text = (if streak.ready then Goals.TEXT.daily else Goals.TEXT.tomorrow):format(
		streak.day,
		streak.reward
	)
	local pityLine = Goals.pity(Config, view)
	pityLabel.Visible = pityLine ~= nil
	if pityLine then
		pityLabel.Text = pityLine
	end
	local found, total = Rules.indexProgress(Config, view)
	indexButton.Text = Goals.TEXT.indexButton:format(found, total, found * 100 // total)
	for _, child in indexPanel:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for order, line in Goals.index(Config, view.index) do
		local row = label({ Text = line, Parent = indexPanel, LayoutOrder = order })
		row.Size = UDim2.new(1, 0, 0, 36)
	end
	expand.Text = if view.expansionCost
		then Goals.TEXT.expandButton:format(view.expansionCost)
		elseif view.compostCost then Goals.TEXT.compostButton:format(
			view.compost + 1,
			view.compostCost
		)
		else Goals.TEXT.expanded
	for _, child in grid:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for bed = 1, view.slots do
		local text = Rules.label(Config, view.beds[tostring(bed)], now)
		button({ Text = text, Parent = grid, LayoutOrder = bed }, function()
			if view.beds[tostring(bed)] then
				remotes.Harvest:FireServer(bed) -- too early: the server answers with a funny fail
			else
				remotes.Plant:FireServer(bed, picked)
			end
		end)
	end
end

-- Game feel (#295): the server confirms each action; other players' rare mutations toast.
local toast = label({
	Visible = false,
	Size = UDim2.fromScale(0.5, 0.06),
	Position = UDim2.fromScale(0.25, 0.6),
})
remotes:WaitForChild("GrowFeel").OnClientEvent:Connect(function(action: string, n: number, ...)
	if action == "Plant" then
		Feedback.play(gui, "Plant", "tap", { target = grid })
	elseif action == "Harvest" or action == "Sell" then
		Feedback.play(gui, action, "reward", { amount = n, target = coins })
	elseif action == "Wow" then
		Feedback.play(gui, "Harvest", "wow", { amount = n, target = coins })
	elseif action == "Fail" then
		Feedback.play(gui, "Fail", "fail", { target = grid })
	elseif action == "Rare" then
		toast.Text, toast.Visible = Goals.TEXT.rare:format(...), true
		task.delay(4, function()
			toast.Visible = false
		end)
	end
end)

remotes:WaitForChild("GardenSync").OnClientEvent:Connect(function(next)
	view = next
	renderTrade()
	render()
end)
task.spawn(function()
	while true do
		task.wait(1)
		render()
	end
end)
-- Leaderboard panel (#324): one tab per configured board over guarded pull remotes.
if Config.leaderboards and #Config.leaderboards > 0 then
	local boards = {}
	for _, def in Config.leaderboards do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	LeaderboardPanel.mount(
		remotes,
		{ boards = boards },
		{ gui = gui, cas = game:GetService("ContextActionService") }
	)
end
OnboardingHint.mount(gui, player) -- server-driven first-minute hints
gui.Parent = player:WaitForChild("PlayerGui")
