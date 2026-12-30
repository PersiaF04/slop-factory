-- Fighter client: phone-first HUD styled by the spec's `style` (Style presets). Rank, coins
-- and stats at the top, the raid boss's health bar, a train button per stat, a technique
-- Hotbar (the six strongest unlocked; a tap, key 1-6 or bumper strikes), Transform with its title card, dojo gear and store buttons. Every action is bound through device/Actions to a key, a gamepad button and a
-- touch button. Display only: the server owns stats, timers, boss health and coins.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Fighter.Config)
local forms = require(ReplicatedStorage.Fighter.Raid).forms(Config) -- the tiers, pure data
local Actions = require(Framework.device.Actions)
local Accessibility = require(Framework.Accessibility)
local AccessibilityPanel = require(Framework.AccessibilityPanel)
local AvatarFx = require(Framework.AvatarFx)
local Device = require(Framework.device.Device)
local Feedback = require(Framework.Feedback)
local Fit = require(Framework.device.Fit)
local Cues = require(Framework.Cues)
local Hotbar = require(Framework.Hotbar)
local LeaderboardPanel = require(Framework.LeaderboardPanel)
local Layout = require(Framework.device.Layout)
local OnboardingHint = require(Framework.OnboardingHint)
local Panels = require(Framework.Panels)
local Rules = require(ReplicatedStorage.Fighter.Rules)
local Slots = require(ReplicatedStorage.Fighter.Slots)
local Style = require(Framework.Style)
local StreakPanel = require(Framework.StreakPanel)
local StyleFx = require(Framework.StyleFx)
local Theme = require(Framework.Theme)
local Topbar = require(Framework.Topbar)
local Ui = require(Framework.Ui)
local remotes = ReplicatedStorage:WaitForChild("FighterRemotes")
local player = Players.LocalPlayer
local style = Style.forAudience(Config.style, Config.audience)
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

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "FighterUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

-- Accessibility settings: syncs update `settings`, which Feedback, StyleFx and AvatarFx honour
-- (#342). Its panel, the daily streak and the boards open from the top-bar menu below.
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)

-- Each element sits at its Slots.luau `Slot` (stack `Index`) via Fit; one font, the style's.
local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled = true
	for key, value in props do
		if key ~= "ClassName" and key ~= "Slot" and key ~= "Index" then
			(l :: any)[key] = value
		end
	end
	if props.Slot then
		Fit.apply(l, props.Slot, props.Index)
	end
	l.Parent = props.Parent or gui
	if l:IsA("TextLabel") or l:IsA("TextButton") then
		-- The audience tier's font and border outline (#208), then the theme's ink and text stroke.
		(l :: any).Font = (Enum.Font :: any)[style.font]
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
			style.outline, Enum.ApplyStrokeMode.Border, l
		Ui.ink(env, l, "body")
	end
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
	local wrap, b = Ui.button(env, { text = props.Text or "", onTap = onTap })
	for key, value in props do
		if
			key ~= "Text"
			and key ~= "ClassName"
			and key ~= "Parent"
			and key ~= "Slot"
			and key ~= "Index"
		then
			(wrap :: any)[key] = value -- position and size land on the shadow wrap
		end
	end
	if props.Slot then
		Fit.apply(wrap, props.Slot, props.Index)
	end
	b.TextScaled = true
	wrap.Parent = props.Parent or gui
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), wrap -- touch target (Layout.MIN_TOUCH)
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
	return b, wrap -- show or hide the wrap: it holds the button and its shadow
end

local header = label({ Slot = Slots.header })
local statsLine = label({ Slot = Slots.stats })
-- The next goal (▶, nearest milestone) over the longer one (★), under the stats line.
local goalLine = label({ Slot = Slots.goals })
local function goalText(icon: string, goal: any?): string
	if not goal then
		return ""
	end
	local stat = if goal.stat then `{goal.stat} ` else ""
	return `{icon} {goal.name} {stat}{math.floor(goal.have)}/{goal.need}`
end
local bossBack = label({ Slot = Slots.boss })
local bossFill = Instance.new("Frame")
bossFill.BackgroundColor3, bossFill.Parent = Color3.fromHex(Config.theme.primary), bossBack
bossFill.Size = UDim2.fromScale(1, 1)
local bossText = label({ Parent = bossBack, BackgroundTransparency = 1, ZIndex = 2 })
bossText.Size = UDim2.fromScale(1, 1) -- over the fill, so the name stays readable
-- Up to four stats (the spec's cap), so DPadRight is free for Ascend. Keys 1-6 are the Hotbar's.
local trainKeys = { Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.R, Enum.KeyCode.F }
local trainPads =
	{ Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.DPadLeft }
for i, stat in Config.stats do
	action(
		`Train{stat}`,
		{
			Text = stat,
			Slot = Slots.train,
			Index = i,
		},
		trainKeys[i],
		trainPads[i],
		function()
			remotes.Train:FireServer(stat)
		end
	)
end

-- The technique Hotbar along the bottom (#586): the six strongest unlocked techniques keep
-- their slots across syncs; a tap, key 1-6 or a bumper sends the Hit intent naming one, and
-- the server checks it is unlocked and off cooldown.
local techniques: { [string]: any } = {}
for _, technique in Config.techniques do
	techniques[technique.id] = technique
end
local bar = Hotbar.new(math.clamp(#Config.techniques, 1, Hotbar.SIZE))
local hotbar: any
hotbar = Hotbar.mount(bar, {
	gui = gui,
	cas = ContextActionService,
	label = function(id)
		return techniques[id].name
	end,
	onSelect = function(id)
		remotes.Hit:FireServer(id)
		if not settings.reducedMotion then
			StyleFx.impact(gui, style)
		end
		local feel = { -- the base damage pops; the server applies multipliers
			target = hotbar and hotbar.buttons[bar.selected :: number],
			amount = techniques[id].damage,
			lowEnd = Device.read().lowEnd,
			settings = settings,
		}
		Feedback.play(gui, "Hit", "reward", feel)
	end,
})
-- Two rows of three (names at 14 pt on a phone); a 44 pt floor, as a 64 one overlaps rows.
for i, button in hotbar.buttons do
	button.Parent = gui
	button:FindFirstChildOfClass("UISizeConstraint").MinSize = Vector2.new(44, 44)
	Fit.apply(button, if i <= 3 then Slots.hotbarLow else Slots.hotbar, (i - 1) % 3 + 1)
end

action(
	"Transform",
	{
		Text = Config.transformation.name,
		Slot = Slots.transform,
		BackgroundColor3 = Color3.fromHex(Config.theme.primary),
	},
	Enum.KeyCode.T,
	Enum.KeyCode.ButtonR2, -- not DPadUp: TopbarPlus takes it to reach the menu icons
	function()
		remotes.Transform:FireServer()
	end
)

local store = table.clone(Config.monetization.passes)
for _, product in Config.monetization.products do
	table.insert(store, product)
end
local storeKeys = { Enum.KeyCode.G, Enum.KeyCode.H }
local storePads = { Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonL3 }
for i, item in store do
	if i > #storeKeys then
		break -- room for two store buttons, each with its own key and gamepad button
	end
	action(
		`Store{i}`,
		{
			Text = item.name,
			Slot = Slots.store,
			Index = i,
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

-- The next dojo gear for coins (hidden once all is owned); the server checks price and order.
local nextGear: any = Config.gear[1]
local gearButton, gearWrap = action(
	"BuyGear",
	{
		Text = Config.gear[1].name,
		Slot = Slots.gear,
	},
	Enum.KeyCode.K,
	Enum.KeyCode.ButtonSelect,
	function()
		if nextGear then
			remotes.BuyGear:FireServer(nextGear.id)
		end
	end
)

-- Full-screen title card when a transformation starts (the style decides its look and length).
local card = label({
	Text = Config.transformation.name,
	Visible = false,
	Slot = Slots.card,
	BackgroundColor3 = Color3.fromHex(style.titleCard.background),
	TextColor3 = Color3.fromHex(Style.titleText(style)),
})

-- Ascend (prestige), shown once the stats reach the next ascension; the server checks again.
local _, ascendWrap = action(
	"Ascend",
	{
		Text = Config.ascension.name,
		Visible = false,
		Slot = Slots.ascend,
		BackgroundColor3 = Color3.fromHex(Config.theme.primary),
	},
	Enum.KeyCode.Z,
	Enum.KeyCode.DPadRight,
	function()
		remotes.Ascend:FireServer()
	end
)

local lastTransform: number? = nil -- the first sync only records it, so joining shows no card
local lastView: any = nil
remotes:WaitForChild("FighterSync").OnClientEvent:Connect(function(view)
	-- Game feel (#295) for server-confirmed changes: a pop per train, a wow per rank or unlock.
	local moments, lowEnd = Rules.moments(lastView, view), Device.read().lowEnd
	lastView = view
	if moments.trained then
		Feedback.play(
			gui,
			"Train",
			"tap",
			{ amount = moments.trained, lowEnd = lowEnd, settings = settings }
		)
	end
	if moments.gear then
		Feedback.play(
			gui,
			"Gear",
			"reward",
			{ target = gearButton, lowEnd = lowEnd, settings = settings }
		)
	end
	if moments.ascended then
		Feedback.play(
			gui,
			"Ascend",
			"wow",
			{ target = header, lowEnd = lowEnd, settings = settings }
		)
	end
	if (moments.rankUp or moments.unlocked) and not moments.ascended then
		Feedback.play(
			gui,
			"RankUp",
			"wow",
			{ target = header, lowEnd = lowEnd, settings = settings }
		)
	end
	local stats = player:FindFirstChild("leaderstats")
	local balance = stats and stats:FindFirstChild(Config.coins)
	header.Text =
		`{view.rank} · {view.rankName} · {Config.coins}: {balance and balance.Value or 0} · 🔥{view.streak}`
	local parts = {}
	for _, stat in Config.stats do
		table.insert(parts, `{stat} {math.floor(view.stats[stat] or 0)}`)
	end
	statsLine.Text = table.concat(parts, "  ")
	-- With every milestone met the raid boss's bar is the goal left on screen.
	goalLine.Text = goalText("▶", view.goals.next) .. "\n" .. goalText("★", view.goals.long)
	goalLine.Visible = goalLine.Text ~= "\n"
	ascendWrap.Visible = view.goals.next.name == Config.ascension.name
	nextGear = Config.gear[view.gear + 1]
	gearWrap.Visible = nextGear ~= nil
	gearButton.Text = if nextGear then `{nextGear.name}\n{nextGear.cost} {Config.coins}` else ""
	local unlocked = {}
	for _, technique in Config.techniques do
		if table.find(view.techniques, technique.id) then
			table.insert(unlocked, technique)
		end
	end
	table.sort(unlocked, function(a, b)
		return a.damage > b.damage
	end)
	local strongest, held = {}, {}
	for i = 1, math.min(bar.size, #unlocked) do
		strongest[unlocked[i].id] = true
	end
	Hotbar.prune(bar, strongest) -- a technique pushed out by a stronger one leaves its slot
	for _, id in bar.slots do
		held[id] = true
	end
	for i = 1, math.min(bar.size, #unlocked) do
		local id = unlocked[i].id
		for slot = 1, bar.size do
			if held[id] then
				break
			elseif bar.slots[slot] == nil then
				held[id] = Hotbar.assign(bar, slot, id)
			end
		end
	end
	hotbar.refresh()
	local fresh = lastTransform ~= nil and view.transformedAt > lastTransform
	lastTransform = view.transformedAt
	if fresh then
		local tier = forms.tiers[1]
		for _, each in forms.tiers do
			tier = if each.id == view.tier then each else tier
		end
		card.Text = tier.name
		if not settings.reducedMotion then
			StyleFx.transition(gui, style)
		end
		Feedback.play(
			gui,
			"Transform",
			"wow",
			{ target = card, lowEnd = Device.read().lowEnd, settings = settings }
		)
		-- On our own avatar (a local effect): charge up, then burst into the tier's form with an
		-- impact flash and its title card. A single-form spec shows the style's strongest aura.
		local function burst()
			if not settings.reducedMotion then
				StyleFx.impact(gui, style)
			end
			card.Visible = true
			task.delay(style.titleCard.seconds, function()
				card.Visible = false
			end)
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		-- Default motion settings until this template reads the player's own (Accessibility).
		local shake = if Device.read().lowEnd then 0 else Accessibility.shake(settings, 0.3)
		if character and tier.palette then
			AvatarFx.charge(character, tier.palette, tier.aura, forms.charge, shake, function()
				burst()
				AvatarFx.form(character, tier.palette, tier.aura, tier.seconds)
			end)
		elseif root and root:IsA("BasePart") then
			if not settings.reducedMotion then
				StyleFx.aura(root, style, #style.auras)
			end
			task.delay(forms.charge + tier.seconds, StyleFx.aura, root, style, 0)
			burst()
		end
	end
end)

remotes:WaitForChild("RaidSync").OnClientEvent:Connect(function(raid)
	local health = Config.raids[1].health
	for _, boss in Config.raids do
		health = if boss.id == raid.boss then boss.health else health
	end
	bossText.Text = `{raid.name} {math.ceil(raid.health)}`
	bossFill.Size = UDim2.fromScale(raid.health / health, 1)
end)

-- Duels: one button challenges the nearest player or accepts an invite; the line above it
-- shows the invite, both health bars as numbers, then the result.
local duelLine = label({ Visible = false, Slot = Slots.duelLine }) -- over the event banner
local duelButton = action(
	"Duel",
	{
		Text = "⚔",
		Slot = Slots.duel,
	},
	Enum.KeyCode.Y,
	Enum.KeyCode.ButtonR3,
	function()
		remotes.Duel:FireServer()
	end
)
local duelShown = 0 -- bumps on every update, so only the latest one may hide the line
remotes:WaitForChild("DuelSync").OnClientEvent:Connect(function(duel)
	duelShown += 1
	local shown = duelShown
	duelLine.Visible = true
	if duel.invite then
		duelLine.Text = `⚔ {duel.invite} ?`
		Feedback.play(gui, "DuelInvite", "tap", { target = duelButton, settings = settings })
	elseif duel.opponent then
		duelLine.Text = `❤ {duel.health}  ⚔  {duel.opponent} ❤ {duel.theirs}`
	elseif duel.won then
		duelLine.Text = `🏆 +{duel.won} {Config.coins}`
		Feedback.play(
			gui,
			"DuelWin",
			"wow",
			{ target = duelLine, amount = duel.won, settings = settings }
		)
	else
		duelLine.Text = if duel.forfeit then "🏆" else "💫"
		Feedback.play(
			gui,
			"DuelEnd",
			if duel.lost then "fail" else "reward",
			{ target = duelLine, settings = settings }
		)
	end
	if not duel.opponent then
		task.delay(if duel.invite then Config.duel.inviteSeconds else 4, function()
			duelLine.Visible = duelLine.Visible and shown ~= duelShown
		end)
	end
end)

-- The timed event banner: on, with its boost and time left, or the countdown to the next one.
-- Pure maths on the server clock (Rules.event), so it needs no remote.
local eventLine = label({ BackgroundTransparency = 0.4, Slot = Slots.event })
task.spawn(function()
	while true do
		local boost, left = Rules.event(Config, math.floor(workspace:GetServerTimeNow()))
		local clock = string.format("%d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
		local name = Config.returns.event.name
		eventLine.Text = if boost > 0
			then `⚡ {name} x{1 + boost} {clock}`
			else `⏳ {name} {clock}`
		eventLine.Visible = not duelLine.Visible -- they share the banner slot
		task.wait(1)
	end
end)

-- Power board: the top three and our own row with the gap to pass the next fighter.
local board = Instance.new("Frame")
board.Name, board.BackgroundTransparency = "PowerBoard", 1
Fit.apply(board, Slots.board)
Instance.new("UIListLayout").Parent = board
board.Parent = gui
local boardRows = {}
for i = 1, 4 do
	boardRows[i] = label({ Parent = board, BackgroundTransparency = 0.4, Visible = false })
	boardRows[i].Size = UDim2.fromScale(1, 0.25)
end
remotes:WaitForChild("BoardSync").OnClientEvent:Connect(function(rows: { string })
	for i, row in boardRows do
		row.Visible, row.Text = rows[i] ~= nil, rows[i] or ""
	end
end)

-- Menus (#730): every panel starts closed and opens from its top-bar icon (TopbarPlus,
-- vendored, MPL-2.0; gamepad-selectable), and opening one closes the rest. A waiting daily
-- claim is a dot on the Daily icon, never a panel that opens by itself. No `cas`: the panels'
-- own shortcuts (Y, L1, X) would take buttons from training and the Hotbar.
local host = { gui = gui, menu = true }
remotes:WaitForChild("StreakSync")
local panels = {
	board = {
		root = board,
		toggle = function()
			board.Visible = not board.Visible
		end,
	},
	settings = AccessibilityPanel.mount(remotes, nil, host),
	daily = StreakPanel.mount(remotes, nil, { gui = gui, menu = true }), -- spelled out for #746
}
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	panels.ranks = LeaderboardPanel.mount(remotes, { boards = boards }, host)
end
local roots = {}
for id, panel in panels do
	roots[id] = panel.root
end
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
local menus = {}
for _, id in { "board", "daily", "settings", "ranks" } do
	if panels[id] then
		-- The panel's own toggle (Ranks fetches its scores); opening closes the others.
		local open = panels[id].toggle
		table.insert(menus, { id = `menu:{id}`, label = Rules.MENU_TEXT[id], open = open })
	end
end
local cueState, cues = Cues.new(), {}
local topbar = Topbar.mount(
	require(ReplicatedStorage.Vendor.TopbarPlus),
	menus,
	cueState,
	function()
		return cues
	end
)
remotes.StreakSync.OnClientEvent:Connect(function(view)
	local today = workspace:GetServerTimeNow() // 86400
	cues = if view.ready then { Cues.dot(`daily:{today}`, "menu:daily") } else {}
	topbar.sync()
end)

Fit.apply(OnboardingHint.mount(gui, player), Slots.hint) -- first-minute hints, then the goal
gui.Parent = player:WaitForChild("PlayerGui")
