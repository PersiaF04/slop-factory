-- Rpg client: mobile-first HUD. Class picker, level/XP/mana readout, the class ability on a
-- big button (also bound through device/Actions: Q on keyboard, X on gamepad), stat point
-- buttons and the gear drop odds board. Display only: the server owns every number.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Rpg.Config)
local Actions = require(Framework.device.Actions)
local Hud = require(ReplicatedStorage.Rpg.Hud)
local Layout = require(Framework.device.Layout)
local OnboardingHint = require(Framework.OnboardingHint)
local Odds = require(Framework.Odds)
local Rules = require(ReplicatedStorage.Rpg.Rules)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RpgUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled = true
	for key, value in props do
		if key ~= "ClassName" then
			(l :: any)[key] = value
		end
	end
	l.Parent = props.Parent or gui
	Instance.new("UICorner").Parent = l
	local text = Instance.new("UITextSizeConstraint")
	text.MinTextSize, text.Parent = Layout.MIN_TEXT, l
	return l
end

local function button(props: { [string]: any }, onTap: () -> ()): any
	props.ClassName = "TextButton"
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromHex(Config.theme.accent)
	local b = label(props)
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), b -- touch target (Layout.MIN_TOUCH)
	b.Activated:Connect(onTap)
	return b
end

local status = label({ Size = UDim2.fromScale(0.5, 0.06), Position = UDim2.fromScale(0.25, 0.02) })

-- Class picker: one big button per class until the server has a class saved.
local picker = Instance.new("Frame")
picker.Size, picker.Position = UDim2.fromScale(0.6, 0.5), UDim2.fromScale(0.2, 0.2)
picker.BackgroundTransparency, picker.Parent = 0.3, gui
label({ Text = Hud.TEXT.pick, Size = UDim2.fromScale(1, 0.2), Parent = picker })
for index, class in Config.classes do
	button({
		Text = class.name,
		Size = UDim2.fromScale(0.3, 0.6),
		Position = UDim2.fromScale(0.025 + (index - 1) * 0.325, 0.3),
		Parent = picker,
	}, function()
		remotes.PickClass:FireServer(class.id)
	end)
end

-- The class ability: a big on-screen button and the Actions binding.
local abilityButton = button({
	Size = UDim2.fromScale(0.16, 0.14),
	Position = UDim2.fromScale(0.8, 0.7),
	BackgroundColor3 = Color3.fromHex(Config.theme.primary),
}, function()
	local ability = Hud.ability(Config, player:GetAttribute("Class") or "")
	if ability then
		remotes.UseAbility:FireServer(ability.id)
	end
end)

local function bindAbility(class: string)
	local ability = Hud.ability(Config, class)
	if not ability then
		return
	end
	abilityButton.Text = ability.name
	Actions.bind(ContextActionService, "Ability", {
		title = ability.name,
		keyboard = { Enum.KeyCode.Q },
		gamepad = { Enum.KeyCode.ButtonX },
	}, function(state)
		if state == Enum.UserInputState.Begin then
			remotes.UseAbility:FireServer(ability.id)
		end
	end)
end

-- Stat buttons spend one point each; the odds board shows the published gear drop odds.
local stats = {}
for index, stat in Rules.STATS do
	stats[stat] = button({
		Size = UDim2.fromScale(0.16, 0.06),
		Position = UDim2.fromScale(0.02, 0.3 + (index - 1) * 0.07),
	}, function()
		remotes.Spend:FireServer(stat, 1)
	end)
end
local pointsLabel =
	label({ Size = UDim2.fromScale(0.16, 0.05), Position = UDim2.fromScale(0.02, 0.24) })

local odds = Instance.new("Frame")
odds.Size, odds.Position = UDim2.fromScale(0.18, 0.3), UDim2.fromScale(0.8, 0.12)
odds.BackgroundTransparency, odds.Parent = 0.5, gui
Instance.new("UIListLayout").Parent = odds
label({ Text = Hud.TEXT.odds, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
for _, row in Odds.rows(Odds.weights(Config.gear.rarities, 1)) do
	label({ Text = row.text, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
end

local function render()
	local class = player:GetAttribute("Class") or ""
	local level, points = player:GetAttribute("Level") or 1, player:GetAttribute("Points") or 0
	picker.Visible = class == ""
	local xp, toNext = player:GetAttribute("Xp") or 0, player:GetAttribute("XpToNext") or 0
	status.Text = Hud.status(level, xp, toNext, player:GetAttribute("Mana") or 0)
	pointsLabel.Text = Hud.points(points)
	abilityButton.Visible = class ~= ""
	for _, stat in Rules.STATS do
		stats[stat].Text = Hud.stat(stat, player:GetAttribute(stat) or 0, points)
		stats[stat].Visible = class ~= ""
	end
end

player:GetAttributeChangedSignal("Class"):Connect(function()
	bindAbility(player:GetAttribute("Class") or "")
	render()
end)
for _, attribute in { "Level", "Xp", "Points", "Mana", table.unpack(Rules.STATS) } do
	player:GetAttributeChangedSignal(attribute):Connect(render)
end
bindAbility(player:GetAttribute("Class") or "")
render()
OnboardingHint.mount(gui, player, 0.12) -- first-minute hints, above the class picker
gui.Parent = player:WaitForChild("PlayerGui")
