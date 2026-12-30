-- Tame client: mobile-first HUD. A taming meter with a big Stop button, the roster with
-- follow toggles, zone travel, lures and pass/product buttons, and followers drawn behind
-- the player. Display only: the server times the meter and owns the roster.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local RunService = game:GetService("RunService")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Tame.Config)
local Cues = require(ReplicatedStorage.Framework.Cues)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Goals = require(ReplicatedStorage.Tame.Goals)
local Hooks = require(ReplicatedStorage.Tame.Hooks)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local Rules = require(ReplicatedStorage.Tame.Rules)
local Slots = require(ReplicatedStorage.Tame.Slots)
local Style = require(ReplicatedStorage.Framework.Style)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Topbar = require(ReplicatedStorage.Framework.Topbar)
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
-- which Feedback plays honour (#342).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
-- Every panel, by id: the menu row's, plus the framework panels the top bar opens (#736).
-- Each opens through its own toggle (the leaderboard asks for scores there); Panels.exclusive
-- below closes the rest.
local PANEL_Z = 2 -- an open panel draws over the banners and the onboarding hint
local panels: { [string]: any } = {}
local menus = {} -- top-bar icons: settings, daily and (with boards) the leaderboard
local function topbarMenu(id: string, mounted: any)
	panels[id], mounted.root.ZIndex = mounted.root, PANEL_Z
	table.insert(menus, { id = `menu:{id}`, label = Rules.TEXT[id], open = mounted.toggle })
end
topbarMenu("settings", AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true }))

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function make(
	class: string,
	parent: Instance,
	props: { [string]: any },
	slot: any?,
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
	end
	o.Parent = parent
	return o
end

-- A tap button at a slot, or (no slot) a row the caller sizes inside a list.
local function button(
	parent: Instance,
	text: string,
	onTap: () -> (),
	slot: any?,
	i: number?
): (any, TextButton)
	local wrap, b = Ui.button(env, { text = text })
	b.TextScaled = true
	if slot then
		Fit.apply(wrap, slot, i)
	end
	wrap.Parent = parent
	make("UISizeConstraint", wrap, { MinSize = Vector2.new(56, 44) }) -- touch target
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
local stop = (
	button(gui, Rules.TEXT.stop, function()
		meter.Visible = false
		remotes.StopTame:FireServer()
	end, Slots.row, table.find(Rules.MENU, "stop"))
)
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

-- Menu panels share the panel slot and start closed; the bottom row opens one at a time.
local lists: { [string]: any } = {}
for index, id in Rules.MENU do
	if id == "stop" then
		continue -- the Stop button above, shown while the meter runs
	end
	panels[id] = make("Frame", gui, {
		Visible = false,
		BackgroundTransparency = 1,
		ZIndex = PANEL_Z,
	}, Slots.panel)
	make("UIListLayout", panels[id], { SortOrder = Enum.SortOrder.LayoutOrder })
	lists[id] = make("ScrollingFrame", panels[id], {
		LayoutOrder = 1,
		Size = UDim2.fromScale(1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	make("UIListLayout", lists[id], {})
	button(gui, Rules.TEXT[id], function()
		Panels.toggle(panels, id)
	end, Slots.row, index)
end
-- A full-width 44 pt row in a menu panel.
local function row(parent: Instance, text: string, onTap: () -> ()): TextButton
	local wrap, b = button(parent, text, onTap)
	wrap.Size = UDim2.new(1, 0, 0, 44)
	return b
end

-- Roster panel with follow toggles, and follower parts drawn behind the character.
local list = lists.roster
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
		local line =
			make("Frame", list, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44) })
		make("UIListLayout", line, { FillDirection = Enum.FillDirection.Horizontal })
		local follow = button(line, text, function()
			if trading then -- while trading, a tap adds or removes it from the offer
				remotes.TradeOffer:FireServer(Trade.toggle(trading.mine, uid))
			else
				remotes.Follow:FireServer(uid, not creature.following)
			end
		end)
		follow.Size = UDim2.fromScale(if maxed then 0.65 else 1, 1)
		if maxed then -- prestige: a Release button beside every max-level creature
			local release = button(line, Rules.TEXT.release, function()
				remotes.Release:FireServer(uid)
			end)
			release.Size = UDim2.fromScale(0.35, 1)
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

for _, zone in Config.zones do
	row(lists.zones, zone.name, function()
		remotes.EnterZone:FireServer(zone.id)
	end)
end
local lure = Config.monetization.products[1]
local lureButton = row(lists.shop, lure.name, function()
	MarketplaceService:PromptProductPurchase(player, lure.id)
end)
for _, pass in Config.monetization.passes do
	row(lists.shop, pass.name, function()
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	end)
end
player:GetAttributeChangedSignal("Lures"):Connect(function()
	lureButton.Text = `{lure.name} ({player:GetAttribute("Lures") or 0})`
end)

-- Return hooks: the daily lure streak panel (StreakSync in, ClaimStreak out) and the
-- hourly Glimmer Surge banner.
remotes:WaitForChild("StreakSync")
topbarMenu("daily", StreakPanel.mount(remotes, nil, { gui = gui, menu = true }))
-- A waiting daily claim is a badge on the Daily icon (Cues), never a panel over the HUD;
-- opening Daily clears it.
local cueState, cues, topbar: any = Cues.new(), {}, nil
remotes.StreakSync.OnClientEvent:Connect(function(view)
	if view.ready then
		table.insert(cues, Cues.dot(`daily:{view.day}`, "menu:daily"))
		if topbar then
			topbar.sync()
		end
	end
end)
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
local people = lists.people
local function listPeople()
	people:ClearAllChildren()
	make("UIListLayout", people, {})
	for _, other in Players:GetPlayers() do
		if other ~= player then
			row(people, Trade.label("ask", other.DisplayName), function()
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
-- An open trade shows both offers above the roster, whose rows add or remove creatures. The
-- header keeps its height on every screen: the offers' three lines at 14 and a 44 pt row.
local TRADE_OFFERS, TRADE_ROW = 3 * 18, 44
local panel = make("Frame", panels.roster, {
	Visible = false,
	Size = UDim2.new(1, 0, 0, TRADE_OFFERS + TRADE_ROW),
})
make("UIListLayout", panel, {})
local offers =
	make("TextLabel", panel, { TextScaled = true, Size = UDim2.new(1, 0, 0, TRADE_OFFERS) })
make("UITextSizeConstraint", offers, { MinTextSize = 14 })
local choices = make("Frame", panel, {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, TRADE_ROW),
})
make("UIListLayout", choices, { FillDirection = Enum.FillDirection.Horizontal })
local confirmWrap, confirm = button(choices, "", function()
	remotes.TradeConfirm:FireServer()
end)
confirmWrap.Size = UDim2.fromScale(0.5, 1)
local cancelWrap = (
	button(choices, Trade.TEXT.cancel, function()
		remotes.TradeCancel:FireServer()
	end)
)
cancelWrap.Size = UDim2.fromScale(0.5, 1)
remotes.TradeAsked.OnClientEvent:Connect(function(name: string)
	status.Text = Trade.label("asked", name, name)
end)
remotes.TradeSync.OnClientEvent:Connect(function(view)
	trading, panel.Visible = view, view ~= nil
	lists.roster.Size = UDim2.new(1, 0, 1, if view then -(TRADE_OFFERS + TRADE_ROW) else 0)
	if view and not panels.roster.Visible then
		Panels.toggle(panels, "roster")
	end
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
	local cas = game:GetService("ContextActionService")
	topbarMenu(
		"board",
		LeaderboardPanel.mount(remotes, { boards = boards }, { gui = gui, cas = cas, menu = true })
	)
end
-- Every panel starts closed and only one shows at a time, however it opened (#740).
Panels.exclusive(panels, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
-- Top-bar icons (TopbarPlus, vendored, gamepad-selectable) for the framework panels.
topbar = Topbar.mount(
	require(ReplicatedStorage.Vendor.TopbarPlus) :: any,
	menus,
	cueState,
	function()
		return cues
	end
)

gui.Parent = player:WaitForChild("PlayerGui")
