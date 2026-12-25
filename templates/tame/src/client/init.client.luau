-- Tame client: mobile-first HUD. A taming meter with a big Stop button, the roster with
-- follow toggles, zone travel, lures and pass/product buttons, and followers drawn behind
-- the player. Display only: the server times the meter and owns the roster.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Tame.Config)
local Goals = require(ReplicatedStorage.Tame.Goals)
local Hooks = require(ReplicatedStorage.Tame.Hooks)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Rules = require(ReplicatedStorage.Tame.Rules)
local Style = require(ReplicatedStorage.Framework.Style)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local accent = Color3.fromHex(Config.theme.accent)
local names = {}
for _, creature in Config.collection.collectibles do
	names[creature.id] = creature.name
end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "TameUI", false
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)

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

local function button(parent: Instance, text: string, size: UDim2, onTap: () -> ()): TextButton
	local b = make("TextButton", parent, { Text = text, TextScaled = true, Size = size })
	b.BackgroundColor3 = accent
	make("UISizeConstraint", b, { MinSize = Vector2.new(56, 44) }) -- touch target
	b.Activated:Connect(onTap)
	return b
end

local status = make("TextLabel", gui, {
	TextScaled = true,
	Size = UDim2.fromScale(0.5, 0.06),
	Position = UDim2.fromScale(0.25, 0.02),
})

-- Next goal (under 2 minutes) and the longer goal, from the synced roster copy.
local goals = make("TextLabel", gui, {
	TextScaled = true,
	Size = UDim2.fromScale(0.5, 0.08),
	Position = UDim2.fromScale(0.25, 0.08),
})
make("UITextSizeConstraint", goals, { MinTextSize = 14 })
local function showGoals(roster: any)
	goals.Text = Goals.hud(Config, roster)
end
showGoals({})

-- Taming meter: fills while the server's meter runs; Stop sends the only other intent.
local meter = make("Frame", gui, {
	Visible = false,
	Size = UDim2.fromScale(0.6, 0.06),
	Position = UDim2.fromScale(0.2, 0.7),
})
local fill = make("Frame", meter, { BackgroundColor3 = accent, Size = UDim2.fromScale(0, 1) })
local startedAt = 0
button(meter, "Stop!", UDim2.new(0.4, 0, 1.6, 0), function()
	meter.Visible = false
	remotes.StopTame:FireServer()
end).Position =
	UDim2.fromScale(0.3, 1.2)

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

remotes.TameResult.OnClientEvent:Connect(function(outcome: string, id: string)
	status.Text = `{names[id] or id}: {outcome}`
end)

-- Roster panel with follow toggles, and follower parts drawn behind the character.
local list = make("ScrollingFrame", gui, {
	Size = UDim2.fromScale(0.3, 0.45),
	Position = UDim2.fromScale(0.68, 0.12),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
make("UIListLayout", list, {})
local followers: { BasePart } = {}
remotes.RosterSync.OnClientEvent:Connect(function(roster)
	showGoals(roster)
	list:ClearAllChildren()
	make("UIListLayout", list, {})
	for _, part in followers do
		part:Destroy()
	end
	table.clear(followers)
	for uid, creature in roster do
		local text = Rules.rosterLabel(Config, creature)
		button(list, text, UDim2.new(1, 0, 0, 44), function()
			remotes.Follow:FireServer(uid, not creature.following)
		end)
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
local lureButton = button(gui, lure.name, UDim2.fromScale(0.26, 0.07), function()
	MarketplaceService:PromptProductPurchase(player, lure.id)
end)
lureButton.Position = UDim2.fromScale(0.72, 0.88)
player:GetAttributeChangedSignal("Lures"):Connect(function()
	lureButton.Text = `{lure.name} ({player:GetAttribute("Lures") or 0})`
end)

-- Return hooks: the daily lure claim and the hourly Glimmer Surge banner.
button(gui, Hooks.TEXT.daily, UDim2.fromScale(0.22, 0.07), function()
	remotes.ClaimDaily:FireServer()
end).Position =
	UDim2.fromScale(0.02, 0.04)
remotes.WelcomeBack.OnClientEvent:Connect(function(bond: number)
	status.Text = string.format(Hooks.TEXT.welcome, math.floor(bond))
end)
remotes.DailyResult.OnClientEvent:Connect(function(paid: number, streak: number)
	status.Text = Hooks.dailyText(paid, streak)
end)
local surge = make("TextLabel", gui, {
	TextScaled = true,
	BackgroundColor3 = accent,
	Size = UDim2.fromScale(0.4, 0.05),
	Position = UDim2.fromScale(0.3, 0.17),
})
make("UITextSizeConstraint", surge, { MinTextSize = 14 })
task.spawn(function()
	while true do
		surge.Text = Hooks.surgeText(workspace:GetServerTimeNow())
		task.wait(1)
	end
end)

OnboardingHint.mount(gui, player, 0.6) -- first-minute hints, between the roster and the meter
gui.Parent = player:WaitForChild("PlayerGui")
