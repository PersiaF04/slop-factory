-- Fighter client: phone-first HUD styled by the spec's `style` (Style presets). Rank, coins
-- and stats at the top, a train button per stat, Transform with its title card, and store
-- buttons. Every action is bound through device/Actions to a key, a gamepad button and a
-- touch button. Display only: the server owns stats, timers, boss health and coins.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Fighter.Config)
local Actions = require(Framework.device.Actions)
local Layout = require(Framework.device.Layout)
local OnboardingHint = require(Framework.OnboardingHint)
local Style = require(Framework.Style)
local remotes = ReplicatedStorage:WaitForChild("FighterRemotes")
local player = Players.LocalPlayer
local style = Style.get(Config.style)
local font = (Enum.Font :: any)[style.font]

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "FighterUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled, l.Font = true, font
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
	local text = Instance.new("UITextSizeConstraint")
	text.MinTextSize, text.Parent = Layout.MIN_TEXT, l
	return l
end

local function action(
	name: string,
	props: { [string]: any },
	keyboard: any,
	gamepad: any,
	onTap: () -> ()
)
	props.ClassName = "TextButton"
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromHex(Config.theme.accent)
	local b = label(props)
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), b -- touch target (Layout.MIN_TOUCH)
	b.Activated:Connect(onTap)
	Actions.bind(
		ContextActionService,
		name,
		{ title = props.Text, keyboard = { keyboard }, gamepad = { gamepad } },
		function(state)
			if state == Enum.UserInputState.Begin then
				onTap()
			end
		end
	)
	return b
end

local header = label({ Size = UDim2.fromScale(0.5, 0.06), Position = UDim2.fromScale(0.25, 0.02) })
local statsLine =
	label({ Size = UDim2.fromScale(0.5, 0.04), Position = UDim2.fromScale(0.25, 0.09) })
local trainKeys =
	{ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local trainPads = {
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonB,
	Enum.KeyCode.DPadLeft,
	Enum.KeyCode.DPadRight,
}
for i, stat in Config.stats do
	action(
		`Train{stat}`,
		{
			Text = stat,
			Size = UDim2.fromScale(0.15, 0.08),
			Position = UDim2.fromScale(0.02 + (i - 1) * 0.16, 0.88),
		},
		trainKeys[i],
		trainPads[i],
		function()
			remotes.Train:FireServer(stat)
		end
	)
end

action(
	"Transform",
	{
		Text = Config.transformation.name,
		Size = UDim2.fromScale(0.2, 0.08),
		Position = UDim2.fromScale(0.4, 0.78),
		BackgroundColor3 = Color3.fromHex(Config.theme.primary),
	},
	Enum.KeyCode.T,
	Enum.KeyCode.DPadUp,
	function()
		remotes.Transform:FireServer()
	end
)

local store = table.clone(Config.monetization.passes)
for _, product in Config.monetization.products do
	table.insert(store, product)
end
local storeKeys = { Enum.KeyCode.G, Enum.KeyCode.H, Enum.KeyCode.J, Enum.KeyCode.K }
local storePads = {
	Enum.KeyCode.DPadDown,
	Enum.KeyCode.ButtonL3,
	Enum.KeyCode.ButtonR3,
	Enum.KeyCode.ButtonSelect,
}
for i, item in store do
	if i > #storeKeys then
		break -- room for four store buttons, each with its own key and gamepad button
	end
	action(
		`Store{i}`,
		{
			Text = item.name,
			Size = UDim2.fromScale(0.14, 0.06),
			Position = UDim2.fromScale(0.02, 0.2 + (i - 1) * 0.08),
		},
		storeKeys[i],
		storePads[i],
		function()
			if item.perk then
				MarketplaceService:PromptGamePassPurchase(player, item.id)
			else
				MarketplaceService:PromptProductPurchase(player, item.id)
			end
		end
	)
end

-- Full-screen title card when a transformation starts (the style decides its look and length).
local card = label({
	Text = Config.transformation.name,
	Visible = false,
	Size = UDim2.fromScale(1, 0.3),
	Position = UDim2.fromScale(0, 0.35),
	BackgroundColor3 = Color3.fromHex(style.titleCard.background),
	TextColor3 = Color3.fromHex(Style.titleText(style)),
})

local lastTransform: number? = nil -- the first sync only records it, so joining shows no card
remotes:WaitForChild("FighterSync").OnClientEvent:Connect(function(view)
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.coins)
	header.Text =
		`{view.rank} · {view.rankName} · {Config.coins}: {balance and balance.Value or 0}`
	local parts = {}
	for _, stat in Config.stats do
		table.insert(parts, `{stat} {math.floor(view.stats[stat] or 0)}`)
	end
	statsLine.Text = table.concat(parts, "  ")
	local fresh = lastTransform ~= nil and view.transformedAt > lastTransform
	lastTransform = view.transformedAt
	if fresh then
		card.Visible = true
		task.delay(style.titleCard.seconds, function()
			card.Visible = false
		end)
	end
end)

OnboardingHint.mount(gui, player) -- server-driven first-minute hints
gui.Parent = player:WaitForChild("PlayerGui")
