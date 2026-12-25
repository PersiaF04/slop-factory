-- Obby client: mobile-first HUD. Stage counter, a skip button (hidden at the finish) and
-- pass buttons that open Roblox purchase prompts, and the global top 10. Display only.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Config = require(ReplicatedStorage.Obby.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local Movement = require(ReplicatedStorage.Framework.Movement)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local Rules = require(ReplicatedStorage.Obby.Rules)
local Style = require(ReplicatedStorage.Framework.Style)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local player = Players.LocalPlayer
local total = #Config.stages
local accent = Color3.fromHex(Config.theme.accent)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "ObbyUI", false
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340).
ReplicatedStorage:WaitForChild("SetAccessibility")
local settings = Accessibility.defaults()
local accessibilitySync = ReplicatedStorage:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
-- One panel at a time (#732): opening one closes every other, so panels never overlap.
local panels: { [string]: any } = {}
panels.settings = AccessibilityPanel.mount(ReplicatedStorage, nil, { gui = gui }).root
-- Daily streak (skip tokens) and live events: StreakSync in, ClaimStreak out (#336).
ReplicatedStorage:WaitForChild("StreakSync")
local streak = StreakPanel.mount(ReplicatedStorage, nil, { gui = gui })
panels.streak = streak.root
-- Daily rewards are a badge on the Daily button, never a blocking panel (#732): the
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

local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled, l.Font = true, (Enum.Font :: any)[style.font]
	for key, value in props do
		if key ~= "ClassName" then
			(l :: any)[key] = value
		end
	end
	l.Parent = gui
	Instance.new("UICorner").Parent = l
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
		style.outline, Enum.ApplyStrokeMode.Border, l
	return l
end

local stageLabel =
	label({ Size = UDim2.fromScale(0.5, 0.07), Position = UDim2.fromScale(0.25, 0.02) })

-- Goals and unlocks come from the server (player attributes): the next checkpoint, the longer
-- climb, and a banner when a trail unlocks.
local nextGoal = label({ Size = UDim2.fromScale(0.5, 0.05), Position = UDim2.fromScale(0.25, 0.1) })
local longGoal =
	label({ Size = UDim2.fromScale(0.5, 0.04), Position = UDim2.fromScale(0.25, 0.16) })
longGoal.BackgroundTransparency = 0.5
local banner = label({
	Size = UDim2.fromScale(0.6, 0.1),
	Position = UDim2.fromScale(0.2, 0.3),
	BackgroundColor3 = accent,
	Visible = false,
})
local function showGoals()
	nextGoal.Text = player:GetAttribute("NextGoal") or ""
	longGoal.Text = player:GetAttribute("LongGoal") or ""
	longGoal.Visible = longGoal.Text ~= ""
end
player:GetAttributeChangedSignal("NextGoal"):Connect(showGoals)
player:GetAttributeChangedSignal("LongGoal"):Connect(showGoals)
player:GetAttributeChangedSignal("Unlocked"):Connect(function()
	banner.Text, banner.Visible = `+ {player:GetAttribute("Unlocked")}`, true
	Feedback.play(gui, "Unlock", "wow", { target = banner, settings = settings })
	task.delay(3, function()
		banner.Visible = false
	end)
end)
showGoals()

local skip = label({
	ClassName = "TextButton",
	Text = "Skip stage",
	BackgroundColor3 = accent,
	Size = UDim2.fromScale(0.3, 0.09),
	Position = UDim2.fromScale(0.68, 0.86),
})
Instance.new("UISizeConstraint", skip).MinSize = Vector2.new(56, 44) -- touch target
local skipProduct = Config.monetization.products[1]
-- Free skip tokens from the daily streak go first; with none left the button sells a skip.
local tokens = label({
	Size = UDim2.fromScale(0.06, 0.05),
	Position = UDim2.fromScale(0.93, 0.83),
	BackgroundColor3 = Color3.fromHex(Config.theme.primary),
})
local function showTokens()
	local count = player:GetAttribute("Skips") or 0
	tokens.Text, tokens.Visible = tostring(count), count > 0 and skip.Visible
end
player:GetAttributeChangedSignal("Skips"):Connect(showTokens)
skip:GetPropertyChangedSignal("Visible"):Connect(showTokens)
skip.Activated:Connect(function()
	Feedback.play(gui, "Tap", "tap", { target = skip, settings = settings })
	if (player:GetAttribute("Skips") or 0) > 0 then
		(ReplicatedStorage:WaitForChild("UseSkip") :: RemoteEvent):FireServer()
	else
		MarketplaceService:PromptProductPurchase(player, skipProduct.id)
	end
end)

for index, pass in Config.monetization.passes do
	local button = label({
		ClassName = "TextButton",
		Text = pass.name,
		Size = UDim2.fromScale(0.22, 0.07),
		Position = UDim2.fromScale(0.02, 0.86 - (index - 1) * 0.08),
	})
	button.Activated:Connect(function()
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
	end)
end

local top = label({
	Size = UDim2.fromScale(0.26, 0.3),
	Position = UDim2.fromScale(0.72, 0.12),
	TextScaled = false,
})
top.TextYAlignment, top.TextXAlignment, top.BackgroundTransparency =
	Enum.TextYAlignment.Top, Enum.TextXAlignment.Left, 0.4

local function refreshBoard()
	local board = ReplicatedStorage:FindFirstChild("Leaderboard")
	local lines = { "Top climbers" }
	local friendGoal = player:GetAttribute("FriendGoal") or ""
	if friendGoal ~= "" then -- the social goal sits above the global board
		table.insert(lines, 1, friendGoal)
	end
	for _, entry in if board then board:GetChildren() else {} do
		local rank, name = string.match(entry.Name, "^(%d+):(.+)$")
		lines[tonumber(rank) :: number + 1] = `{rank}. {name}  stage {entry.Value}`
	end
	local laps, fastest = ReplicatedStorage:FindFirstChild("FastestLaps"), {}
	for _, entry in if laps then laps:GetChildren() else {} do
		local rank, name = string.match(entry.Name, "^(%d+):(.+)$")
		fastest[tonumber(rank) :: number] = `{rank}. {name}  {Rules.clock(entry.Value / 10)}`
	end
	if #fastest > 0 then
		table.insert(lines, "")
		table.move(fastest, 1, #fastest, #lines + 1, lines)
	end
	top.Text = table.concat(lines, "\n")
end

task.spawn(function()
	local stage = player:WaitForChild("leaderstats"):WaitForChild("Stage")
	local stats = player:WaitForChild("leaderstats")
	local deaths, last = stats:WaitForChild("Deaths") :: IntValue, stage.Value
	local function refresh()
		skip.Visible = stage.Value <= total
		if stage.Value > last then -- game feel (#295): every server-confirmed checkpoint answers
			Feedback.play(gui, "Checkpoint", "reward", { target = stageLabel, settings = settings })
		end
		last = stage.Value
	end
	stage.Changed:Connect(refresh)
	deaths.Changed:Connect(function() -- the funny fail: a wobble, never a punishment
		Feedback.play(gui, "Fall", "fail", { target = stageLabel, settings = settings })
	end)
	refresh()
	task.spawn(function() -- the stage counter plus the clean lap's running time, 10 times a second
		while true do
			local start = player:GetAttribute("RunStart") or 0
			local lap = if start > 0 and stage.Value <= total
				then `  {Rules.clock(workspace:GetServerTimeNow() - start)}`
				else ""
			stageLabel.Text = Rules.stageLabel(stage.Value, total) .. lap
			task.wait(0.1)
		end
	end)
	while true do
		refreshBoard()
		task.wait(30)
	end
end)

-- Sprint (#590): hold it while the stamina bar lasts. It stacks with the named multipliers the
-- server set on the Humanoid (pass perks); the server's plausibility check caps the speed.
local stamina, sprintHeld = Movement.fresh(), false
local bar = Instance.new("Frame")
bar.BackgroundColor3, bar.BorderSizePixel = accent, 0
bar.Position, bar.Size, bar.Parent = UDim2.fromScale(0.4, 0.96), UDim2.fromScale(0.2, 0.012), gui
Actions.bind(ContextActionService, "Sprint", {
	title = Rules.TEXT.sprint,
	keyboard = { Enum.KeyCode.LeftShift },
	gamepad = { Enum.KeyCode.ButtonL3 },
}, function(state)
	sprintHeld = state == Enum.UserInputState.Begin
end)
RunService.Heartbeat:Connect(function(dt)
	stamina = Movement.stamina(stamina, sprintHeld, dt)
	bar.Size = UDim2.fromScale(0.2 * stamina.value, 0.012)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local multipliers = Movement.fromAttributes(humanoid:GetAttributes())
		multipliers.Sprint = if stamina.sprinting then Movement.SPRINT_FACTOR else nil
		humanoid.WalkSpeed = Movement.speed(Movement.BASE_SPEED, multipliers)
	end
end)

OnboardingHint.mount(gui, player, 0.5) -- first-minute hints, under the leaderboard
-- Leaderboard panel (#324): one tab per configured board over guarded pull remotes.
if Config.leaderboards and #Config.leaderboards > 0 then
	local boards = {}
	for _, def in Config.leaderboards do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	panels.boards = LeaderboardPanel.mount(
		ReplicatedStorage,
		{ boards = boards },
		{ gui = gui, cas = game:GetService("ContextActionService") }
	).root
end
Panels.exclusive(panels, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
gui.Parent = player:WaitForChild("PlayerGui")
