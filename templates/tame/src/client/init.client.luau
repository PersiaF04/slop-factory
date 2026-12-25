-- Tame client: mobile-first HUD. A taming meter with a big Stop button, the roster with
-- follow toggles, zone travel, lures and pass/product buttons, and followers drawn behind
-- the player. Display only: the server times the meter and owns the roster.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Tame.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Goals = require(ReplicatedStorage.Tame.Goals)
local Hooks = require(ReplicatedStorage.Tame.Hooks)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Rules = require(ReplicatedStorage.Tame.Rules)
local Slots = require(ReplicatedStorage.Tame.Slots)
local Style = require(ReplicatedStorage.Framework.Style)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Ui = require(ReplicatedStorage.Framework.Ui)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local Trade = require(ReplicatedStorage.Tame.Trade)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local accent = Color3.fromHex(Config.theme.accent)
local names = {}
for _, creature in Config.collection.collectibles do
	names[creature.id] = creature.name
end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "TameUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)
-- The #778 look: every HUD node is built from the spec palette's theme via Ui primitives.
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
	theme = Theme.fromSpec(Config.theme, style),
	tweens = game:GetService("TweenService"),
}

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#342).
remotes:WaitForChild("SetAccessibility")
local settings = Accessibility.defaults()
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
AccessibilityPanel.mount(remotes, nil, { gui = gui })

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function make(class: string, parent: Instance, props: { [string]: any }, slot: any?): any
	local o = Instance.new(class)
	if slot then
		Fit.apply(o, slot)
	end
	for key, value in props do
		(o :: any)[key] = value
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		Ui.ink(env, o, "body")
	end
	o.Parent = parent
	return o
end

local function button(
	parent: Instance,
	text: string,
	size: UDim2?,
	onTap: () -> (),
	slot: any?
): TextButton
	local wrap, b = Ui.button(env, { text = text })
	b.TextScaled = true
	if slot then
		Fit.apply(wrap, slot)
	elseif size then
		wrap.Size = size
	end
	wrap.Parent = parent
	make("UISizeConstraint", b, { MinSize = Vector2.new(56, 44) }) -- touch target
	b.Activated:Connect(function()
		Feedback.play(gui, "Tap", "tap", { target = b, settings = settings })
		onTap()
	end)
	return wrap, b
end

local status = make("TextLabel", gui, { TextScaled = true }, Slots.status)
make("UITextSizeConstraint", status, { MinTextSize = 14 })

-- Next goal (under 2 minutes) and the longer goal, from the synced roster copy.
local goals = make("TextLabel", gui, { TextScaled = true }, Slots.goals)
make("UITextSizeConstraint", goals, { MinTextSize = 14 })
local function showGoals(roster: any)
	goals.Text = Goals.hud(Config, roster, player:GetAttribute("Blessings") or 0)
end
showGoals({})

-- Taming meter: fills while the server's meter runs; Stop sends the only other intent.
local meter = make("Frame", gui, { Visible = false }, Slots.meter)
local fill = make("Frame", meter, { BackgroundColor3 = accent, Size = UDim2.fromScale(0, 1) })
local startedAt = 0
local stop = (button(gui, Rules.TEXT.stop, nil, function()
	meter.Visible = false
	remotes.StopTame:FireServer()
end, Slots.stop))
stop.Visible = false
meter:GetPropertyChangedSignal("Visible"):Connect(function()
	stop.Visible = meter.Visible -- Stop shows only while the meter runs
end)

local function prompt(part: Instance)
	if part:IsA("BasePart") and part:GetAttribute("Creature") then
		local p = make("ProximityPrompt", part, {
			ActionText = "Tame",
			ObjectText = names[part:GetAttribute("Creature")] or "",
			MaxActivationDistance = Rules.REACH,
		})
		p.Triggered:Connect(function()
			remotes.StartTame:FireServer(part.Name)
			startedAt, meter.Visible = os.clock(), true
		end)
	end
end
local wild = workspace:WaitForChild("Wild")
wild.ChildAdded:Connect(prompt)
for _, part in wild:GetChildren() do
	prompt(part)
end

-- Game feel (#295): a tame pops and bursts (rarer ones are a "wow"); a miss is the funny
-- fail, the creature zooming off; every server-confirmed result answers with Feedback.
remotes.TameResult.OnClientEvent:Connect(function(outcome: string, id: string)
	status.Text = Rules.outcomeText(outcome, names[id] or id)
	local kind = Rules.outcomeFeel(Config, outcome, id)
	if kind == "fail" then
		Feedback.play(gui, "Miss", "fail", { target = status, settings = settings })
	elseif kind then
		Feedback.play(gui, "Tame", kind, { amount = 1, target = status, settings = settings })
	end
end)

-- Roster panel with follow toggles, and follower parts drawn behind the character.
local list = make("ScrollingFrame", gui, {
	Size = UDim2.fromScale(0.3, 0.45),
	Position = UDim2.fromScale(0.68, 0.12),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
make("UIListLayout", list, {})
local followers: { BasePart } = {}
local trading: any = nil -- the open trade's view from the server, or nil
local levels: { [string]: number } = {}
remotes.RosterSync.OnClientEvent:Connect(function(roster)
	showGoals(roster)
	for uid, creature in roster do
		local level = Rules.level(Config, creature.bond)
		if levels[uid] and level > levels[uid] then
			Feedback.play(gui, "LevelUp", "reward", { target = goals, settings = settings })
		end
		levels[uid] = level
	end
	list:ClearAllChildren()
	make("UIListLayout", list, {})
	for _, part in followers do
		part:Destroy()
	end
	table.clear(followers)
	for uid, creature in roster do
		local text = Rules.rosterLabel(Config, creature)
		local maxed = Rules.level(Config, creature.bond) >= Config.bond.maxLevel
		local row = button(list, text, UDim2.new(if maxed then 0.65 else 1, 0, 0, 44), function()
			if trading then -- while trading, a tap adds or removes it from the offer
				remotes.TradeOffer:FireServer(Trade.toggle(trading.mine, uid))
			else
				remotes.Follow:FireServer(uid, not creature.following)
			end
		end)
		if maxed then -- prestige: a Release button beside every max-level creature
			button(row, Rules.TEXT.release, UDim2.fromScale(0.5, 1), function()
				remotes.Release:FireServer(uid)
			end).Position =
				UDim2.fromScale(1.02, 0)
		end
		if creature.following then
			local part = make(
				"Part",
				workspace,
				{ Anchored = true, CanCollide = false, Size = Vector3.one * 2 }
			)
			table.insert(followers, part)
		end
	end
end)
RunService.RenderStepped:Connect(function()
	if meter.Visible then
		fill.Size = UDim2.fromScale(Rules.meter(Config, os.clock() - startedAt), 1)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		for n, part in followers do
			local o = Rules.followOffset(n)
			part.CFrame = (root :: BasePart).CFrame * CFrame.new(o[1], o[2], o[3])
		end
	end
end)

for index, zone in Config.zones do
	button(gui, zone.name, UDim2.fromScale(0.22, 0.07), function()
		remotes.EnterZone:FireServer(zone.id)
	end).Position =
		UDim2.fromScale(0.02, 0.12 + (index - 1) * 0.08)
end
for index, pass in Config.monetization.passes do
	button(gui, pass.name, UDim2.fromScale(0.22, 0.07), function()
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	end).Position =
		UDim2.fromScale(0.02, 0.88 - (index - 1) * 0.08)
end
local lure = Config.monetization.products[1]
local lureWrap, lureButton = button(gui, lure.name, UDim2.fromScale(0.26, 0.07), function()
	MarketplaceService:PromptProductPurchase(player, lure.id)
end)
lureWrap.Position = UDim2.fromScale(0.72, 0.88)
player:GetAttributeChangedSignal("Lures"):Connect(function()
	lureButton.Text = `{lure.name} ({player:GetAttribute("Lures") or 0})`
end)

-- Return hooks: the daily lure streak panel (StreakSync in, ClaimStreak out), placed above
-- the zone buttons, and the hourly Glimmer Surge banner.
remotes:WaitForChild("StreakSync")
StreakPanel.mount(remotes, nil, { gui = gui }).open.Position = UDim2.fromScale(0.02, 0.04)
remotes.WelcomeBack.OnClientEvent:Connect(function(bond: number)
	status.Text = string.format(Hooks.TEXT.welcome, math.floor(bond))
end)
remotes.DailyResult.OnClientEvent:Connect(function(paid: number, streak: number)
	status.Text = Hooks.dailyText(paid, streak)
	if paid > 0 then
		Feedback.play(
			gui,
			"Daily",
			"reward",
			{ amount = paid, target = status, settings = settings }
		)
	end
end)
local surge = make("TextLabel", gui, { TextScaled = true, BackgroundColor3 = accent }, Slots.surge)
make("UITextSizeConstraint", surge, { MinTextSize = 14 })
task.spawn(function()
	while true do
		surge.Text = Hooks.surgeText(workspace:GetServerTimeNow())
		task.wait(1)
	end
end)

-- Trading: a button per other player (both must ask), then a panel with both offers.
local people = make("Frame", gui, {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(0.3, 0.2),
	Position = UDim2.fromScale(0.68, 0.58),
})
make("UIListLayout", people, {})
local function listPeople()
	people:ClearAllChildren()
	make("UIListLayout", people, {})
	for _, other in Players:GetPlayers() do
		if other ~= player then
			button(people, Trade.label("ask", other.DisplayName), UDim2.new(1, 0, 0, 44), function()
				remotes.TradeAsk:FireServer(other.UserId)
			end)
		end
	end
end
Players.PlayerAdded:Connect(listPeople)
Players.PlayerRemoving:Connect(function()
	task.defer(listPeople)
end)
listPeople()
local panel = make("Frame", gui, {
	Visible = false,
	Size = UDim2.fromScale(0.4, 0.3),
	Position = UDim2.fromScale(0.3, 0.3),
})
local offers = make("TextLabel", panel, { TextScaled = true, Size = UDim2.fromScale(1, 0.6) })
make("UITextSizeConstraint", offers, { MinTextSize = 14 })
local confirmWrap, confirm = button(panel, "", UDim2.fromScale(0.48, 0.3), function()
	remotes.TradeConfirm:FireServer()
end)
confirmWrap.Position = UDim2.fromScale(0, 0.65)
button(panel, Trade.TEXT.cancel, UDim2.fromScale(0.48, 0.3), function()
	remotes.TradeCancel:FireServer()
end).Position =
	UDim2.fromScale(0.52, 0.65)
remotes.TradeAsked.OnClientEvent:Connect(function(name: string)
	status.Text = Trade.label("asked", name, name)
end)
remotes.TradeSync.OnClientEvent:Connect(function(view)
	trading, panel.Visible = view, view ~= nil
	if view then
		local theirs = {}
		for _, id in view.theirs do
			table.insert(theirs, names[id] or id)
		end
		offers.Text = Trade.label("offers", view.with, #view.mine, table.concat(theirs, ", "))
		confirm.Text = Trade.label(if view.confirmed[1] then "waiting" else "confirm")
	end
end)

OnboardingHint.mount(gui, player, Slots.hint.pos[2]) -- first-minute hints, under the surge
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
gui.Parent = player:WaitForChild("PlayerGui")
