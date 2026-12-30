-- Tycoon client: mobile-first HUD. Cash and collector readouts, a rebirth button with its cost,
-- pass and product buttons that open Roblox purchase prompts, and price tags over build pads.
-- Display only: the server owns every balance and purchase.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local RunService = game:GetService("RunService")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)

local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Config = require(ReplicatedStorage.Tycoon.Config)
local Cues = require(ReplicatedStorage.Framework.Cues)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local GoalRail = require(ReplicatedStorage.Framework.GoalRail)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local Panels = require(ReplicatedStorage.Framework.Panels)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Rebirth = require(ReplicatedStorage.Framework.Rebirth)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)
local SessionHooks = require(ReplicatedStorage.Framework.SessionHooks)
local Rules = require(ReplicatedStorage.Tycoon.Rules)
local Slots = require(ReplicatedStorage.Tycoon.Slots)
local Style = require(ReplicatedStorage.Framework.Style)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Ui = require(ReplicatedStorage.Framework.Ui)
local Visits = require(ReplicatedStorage.Framework.Visits)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "TycoonUI", false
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

-- Accessibility settings panel on the shared remotes (#340).
-- Syncs update `settings`, which the rolling cash counter honours (reduced motion snaps it).
ReplicatedStorage:WaitForChild("SetAccessibility")
local accessibilitySync = ReplicatedStorage:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
local accessibility = AccessibilityPanel.mount(ReplicatedStorage, nil, { gui = gui, menu = true })

-- Daily Cash streak and live events: StreakSync in, ClaimStreak out (#335).
ReplicatedStorage:WaitForChild("StreakSync")
local daily = StreakPanel.mount(ReplicatedStorage, nil, { gui = gui, menu = true })

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function label(props: { [string]: any }, slot: Fit.Slot?, i: number?): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled = true
	Ui.ink(env, l, "body")
	for key, value in props do
		if key ~= "ClassName" then
			(l :: any)[key] = value
		end
	end
	if slot then
		Fit.apply(l, slot, i)
	end
	l.Parent = props.Parent or gui
	Instance.new("UICorner").Parent = l
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
		style.outline, Enum.ApplyStrokeMode.Border, l
	return l
end

local function button(text: string, slot: Fit.Slot, i: number?, onTap: () -> ()): any
	local wrap, b = Ui.button(env, { text = text, onTap = onTap })
	b.TextScaled = true
	Fit.apply(wrap, slot, i)
	wrap.Parent = gui
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), b -- touch target
	return b
end

local cash = label({}, Slots.cash)
local pending = label({}, Slots.pending)
-- Goal rail (#295 part 17): the next build (or rebirth) and the next rebirth, worded by the
-- server with their waits; bars ease toward live progress, glow past 80% and flash when done.
local rail, slots, glow, flashUntil = GoalRail.new(), {}, Color3.fromRGB(255, 205, 70), {}
for i = 1, 2 do
	local frame = Instance.new("Frame")
	Fit.apply(frame, Slots.goals, i)
	frame.BackgroundTransparency, frame.Parent = 0.5, gui
	local fill = Instance.new("Frame")
	fill.Size, fill.BorderSizePixel, fill.Parent = UDim2.fromScale(0, 1), 0, frame
	fill.BackgroundColor3 = Color3.fromHex(Config.theme.primary)
	local text = label({ Parent = frame, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	slots[i] = { frame = frame, fill = fill, text = text, idle = frame.BackgroundColor3 }
end
local goal = slots[1].frame
task.spawn(function()
	while true do
		local rebirths = player:GetAttribute("Rebirths") or 0
		local goals = {
			{
				id = player:GetAttribute("GoalId") or "",
				text = player:GetAttribute("Goal") or "",
				progress = player:GetAttribute("GoalProgress") or 0,
			},
			{
				id = `long{rebirths}`,
				text = player:GetAttribute("LongGoal") or "",
				progress = player:GetAttribute("LongProgress") or 0,
			},
		}
		for i, shown in GoalRail.step(rail, goals, 0.1) do
			local slot = slots[i]
			flashUntil[i] = if shown.effect == "celebrate" then os.clock() + 0.6 else flashUntil[i]
			local lit = shown.effect == "pulse" or os.clock() < (flashUntil[i] or 0)
			slot.text.Text = `{shown.horizon}: {shown.text}`
			slot.fill.Size = UDim2.fromScale(shown.fill, 1)
			slot.frame.BackgroundColor3 = if lit then glow else slot.idle
		end
		task.wait(0.1)
	end
end)
-- Return hooks, also worded by the server: the streak with tomorrow's reward, and a live event.
local streak = label({}, Slots.streak)
local event = label({}, Slots.event)
local social = label({}, Slots.social)

local rebirth = button("Rebirth", Slots.rebirth, nil, function()
	ReplicatedStorage:WaitForChild("Rebirth"):FireServer()
end)

for index, pass in Config.monetization.passes do
	button(pass.name, Slots.passes, index, function()
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	end)
end
for index, product in Config.monetization.products do
	button(product.name, Slots.products, index, function()
		MarketplaceService:PromptProductPurchase(player, product.id)
	end)
end

-- Leaderboard panel (#324): one tab per configured board, served by the server's
-- guarded LeaderboardRequest remote; opens by touch or the device action binding.
local boards: any = nil
if Config.leaderboards and #Config.leaderboards > 0 then
	local defs = {}
	for _, def in Config.leaderboards do
		table.insert(defs, { id = def.id, title = def.stat })
	end
	boards = LeaderboardPanel.mount(
		ReplicatedStorage,
		{ boards = defs },
		{ gui = gui, cas = game:GetService("ContextActionService"), menu = true }
	)
end

-- Visits: hop to the next plot whose host lets you in; choose who may visit yours.
local lastHost: number? = nil
local function visit()
	local userIds = {}
	for _, other in Players:GetPlayers() do
		table.insert(userIds, other.UserId)
	end
	lastHost = Visits.nextHost(userIds, player.UserId, lastHost)
	if lastHost then
		ReplicatedStorage:WaitForChild("Visit"):FireServer(lastHost) -- the server checks the host
	end
end
button(Rules.VISIT.visit, Slots.visit, nil, visit)
Actions.bind(game:GetService("ContextActionService"), "Visit", {
	title = Rules.VISIT.visit,
	keyboard = { Enum.KeyCode.V },
	gamepad = { Enum.KeyCode.ButtonY },
}, function(state)
	if state == Enum.UserInputState.Begin then
		visit()
	end
end)
local function visitSetting(): string
	return player:GetAttribute("Visits") or "friends"
end
local settingButton = button(
	Rules.VISIT.setting[visitSetting()],
	Slots.visitSetting,
	nil,
	function()
		ReplicatedStorage:WaitForChild("VisitSetting")
			:FireServer(Visits.nextSetting(visitSetting()))
	end
)
player:GetAttributeChangedSignal("Visits"):Connect(function()
	settingButton.Text = Rules.VISIT.setting[visitSetting()]
end)

-- "While you were away" on return (server-worded), for a few seconds under the HUD.
local away = label({}, Slots.away)
local function showAway()
	local text = player:GetAttribute("Away")
	away.Text, away.Visible = text or "", text ~= nil
	task.delay(8, function()
		away.Visible = false
	end)
end
player:GetAttributeChangedSignal("Away"):Connect(showAway)
showAway()

-- Reward feedback (#295 part 18): the cash readout rolls to each new balance, never jumps.
local CASH_ROLL_SECONDS = 0.6
local cashRoll, cashTarget = RewardFx.roller(0), 0
local function showCash()
	local value = RewardFx.roll(
		cashRoll,
		cashTarget,
		os.clock(),
		Accessibility.tween(settings, CASH_ROLL_SECONDS)
	)
	cash.Text = `{Config.cash}: {Rules.abbreviate(value)}`
end
RunService.RenderStepped:Connect(function()
	if cashRoll.shown ~= cashTarget then
		showCash()
	end
end)

local function refresh()
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.cash)
	cashTarget = balance and balance.Value or 0
	showCash()
	pending.Text = `Collector: {Rules.abbreviate(player:GetAttribute("Pending") or 0)}`
	local cost = Rebirth.cost(Config.rebirth, player:GetAttribute("Rebirths") or 0)
	rebirth.Text = `Rebirth ({Rules.abbreviate(cost)})`
	streak.Text, event.Text =
		player:GetAttribute("Streak") or "", player:GetAttribute("Event") or ""
	event.Visible = event.Text ~= ""
	social.Text = player:GetAttribute("Social") or ""
	social.Visible = social.Text ~= ""
end

-- The menu column (#737): every panel starts closed and Panels.exclusive keeps at most one
-- open, however it opened (menu button, key or gamepad binding). The session summary joins
-- the same exclusivity from its own thumb-zone button.
local roots: { [string]: any } = {}
local menu = {
	{ "Daily", "daily" },
	{ "Settings", "settings" },
}
if boards then
	table.insert(menu, 2, { "Boards", "boards" })
end

-- Session summary (#295 part 20): what this session earned and the gap to the next rebirth,
-- one tap away whenever the player pauses.
local session = Rules.session()
local sessionPanel = label({ Visible = false }, Slots.session)
roots.session = sessionPanel
button(Rules.SESSION.button, Slots.sessionButton, nil, function()
	local cost = Rebirth.cost(Config.rebirth, player:GetAttribute("Rebirths") or 0)
	local lines = SessionHooks.summary(
		Rules.sessionGains(Config, session),
		Rules.sessionMilestone(cashTarget, cost)
	)
	sessionPanel.Text = table.concat(lines, "\n")
	Panels.toggle(roots, "session")
end)
roots.daily, roots.settings = daily.root, accessibility.root
if boards then
	roots.boards = boards.root
end
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
local dailyButton
for i, entry in menu do
	local made = button(entry[1], Slots.menu, i, function()
		Panels.toggle(roots, entry[2])
	end)
	if entry[2] == "daily" then
		dailyButton = made
	end
end
-- A waiting claim dots the Daily button instead of opening a blocking panel.
ReplicatedStorage:WaitForChild("StreakSync").OnClientEvent:Connect(function(view)
	if dailyButton then
		dailyButton.Text = if view.ready then "Daily •" else "Daily"
	end
end)

-- Game feel (#295): the server confirms each action; a jam is the comedy block's funny fail.
task.spawn(function()
	ReplicatedStorage:WaitForChild("Feel").OnClientEvent:Connect(function(action: string, n: number)
		Rules.record(session, action, n)
		if action == "Buy" then
			Feedback.play(gui, "Buy", "reward", { amount = n, target = cash })
		elseif action == "Collect" then
			Feedback.play(gui, "Collect", "reward", { amount = n, target = cash })
		elseif action == "Rebirth" then
			Feedback.play(gui, "Rebirth", "wow", { target = rebirth })
		elseif action == "Jam" then
			Feedback.play(gui, "Jam", "fail", { target = goal })
		end
	end)
end)

-- Price tag over every build pad the server shows (its "Label" attribute).
local function tag(part: Instance)
	local text = part:GetAttribute("Label")
	if part:IsA("BasePart") and text then
		local board = Instance.new("BillboardGui")
		board.StudsOffset, board.Size = Vector3.new(0, 3, 0), UDim2.fromOffset(160, 40)
		board.AlwaysOnTop = true
		label({ Parent = board, Text = text, Size = UDim2.fromScale(1, 1) })
		board.Parent = part
	end
end
workspace.DescendantAdded:Connect(tag)
for _, part in workspace:GetDescendants() do
	tag(part)
end

player:GetAttributeChangedSignal("Pending"):Connect(refresh)
player:GetAttributeChangedSignal("Rebirths"):Connect(refresh)
player:GetAttributeChangedSignal("Streak"):Connect(refresh)
player:GetAttributeChangedSignal("Event"):Connect(refresh)
player:GetAttributeChangedSignal("Social"):Connect(refresh)
task.spawn(function()
	player:WaitForChild("leaderstats"):WaitForChild(Config.cash).Changed:Connect(refresh)
	refresh()
end)
refresh()
-- Attention cues (#295 part 19): at most three marks; the nudge waits for 20 s with no build or
-- collect (server-confirmed, so it never reads raw input).
local cueState, marks, seen = Cues.new(), {}, { pending = 0, goal = nil }
local frames = { rebirth = rebirth, collector = pending, goal = goal }
task.spawn(function()
	while true do
		local stats = player:FindFirstChild("leaderstats")
		local balance = stats and stats:FindFirstChild(Config.cash) :: any
		local held, goalId = player:GetAttribute("Pending") or 0, player:GetAttribute("GoalId")
		Cues.step(cueState, 0.5, held < seen.pending or goalId ~= seen.goal)
		seen.pending, seen.goal = held, goalId
		for _, mark in marks do
			mark:Destroy()
		end
		table.clear(marks)
		for _, cue in
			Rules.cues(Cues, cueState, {
				cash = if balance then balance.Value else 0,
				pending = held,
				rebirthCost = Rebirth.cost(Config.rebirth, player:GetAttribute("Rebirths") or 0),
				goalId = goalId or "",
				goalProgress = player:GetAttribute("GoalProgress") or 0,
			})
		do
			table.insert(marks, Cues.mark(frames[cue.on], cue))
		end
		task.wait(0.5)
	end
end)

OnboardingHint.mount(gui, player) -- server-driven first-minute hints
gui.Parent = player:WaitForChild("PlayerGui")
