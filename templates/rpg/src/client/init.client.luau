-- Rpg client: mobile-first HUD. Class picker, level/XP/mana readout, the class ability on a
-- big button (also bound through device/Actions: Q on keyboard, X on gamepad), stat point
-- buttons, gear drop and dungeon chest odds, quest board, party, bag and store.
-- Display only: the server owns every number.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Rpg.Config)
local Dungeon = require(ReplicatedStorage.Rpg.Dungeon)
local Actions = require(Framework.device.Actions)
local Accessibility = require(Framework.Accessibility)
local AccessibilityPanel = require(Framework.AccessibilityPanel)
local StreakPanel = require(Framework.StreakPanel)
local Cues = require(Framework.Cues)
local Feedback = require(Framework.Feedback)
local LeaderboardPanel = require(Framework.LeaderboardPanel)
local GoalRail = require(Framework.GoalRail)
local Hooks = require(ReplicatedStorage.Rpg.Hooks)
local Combat = require(ReplicatedStorage.Rpg.Combat)
local Hud = require(ReplicatedStorage.Rpg.Hud)
local Fit = require(Framework.device.Fit)
local Layout = require(Framework.device.Layout)
local OnboardingHint = require(Framework.OnboardingHint)
local Odds = require(Framework.Odds)
local Panels = require(Framework.Panels)
local RewardFx = require(Framework.RewardFx)
local SessionHooks = require(Framework.SessionHooks)
local StatusScreens = require(Framework.StatusScreens)
local Topbar = require(Framework.Topbar)
local Rules = require(ReplicatedStorage.Rpg.Rules)
local Slots = require(ReplicatedStorage.Rpg.Slots)
local Style = require(Framework.Style)
local Theme = require(Framework.Theme)
local Ui = require(Framework.Ui)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)
-- The #778 look: every HUD node is built from the spec palette's theme via Ui primitives.
-- A fresh Palette literal (secondary optional): the strict checker rejects Config's sealed
-- two-field table where a Palette is expected.
local palette: Theme.Palette = { primary = Config.theme.primary, accent = Config.theme.accent }
-- The player's Accessibility settings (synced below); Ui reads reducedMotion live (#778).
local motion = Accessibility.defaults()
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
		return motion.reducedMotion
	end,
}

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "RpgUI", false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of notches and the top bar

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `motion`,
-- which Feedback and RewardFx plays honour (#342).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	motion = next
end)
-- Framework panels open from the HUD menu (#722): no buttons of their own, and the streak
-- panel never opens itself on join; a waiting claim is a badge on the Daily button.
local settingsPanel = AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true })
settingsPanel.root.ZIndex = 5 -- these place themselves, so they draw above the HUD's notices
-- Daily XP streak and live events: StreakSync in, ClaimStreak out (#337).
remotes:WaitForChild("StreakSync")
local streakPanel = StreakPanel.mount(remotes, nil, { gui = gui, menu = true })
streakPanel.root.ZIndex = 5

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
local ranksPanel: any = nil
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	local host = { gui = gui, cas = ContextActionService, menu = true }
	ranksPanel = LeaderboardPanel.mount(remotes, { boards = boards }, host)
	ranksPanel.root.ZIndex = 5
end

-- Every HUD element sits at a Slots.luau slot (device/Fit): `slot` and its stack index `i`.
local function label(props: { [string]: any }): any
	local l = Instance.new(props.ClassName or "TextLabel")
	l.TextScaled, l.Font = true, (Enum.Font :: any)[style.font]
	if props.slot then
		Fit.apply(l, props.slot, props.i)
	end
	for key, value in props do
		if key ~= "ClassName" and key ~= "slot" and key ~= "i" then
			(l :: any)[key] = value
		end
	end
	l.Parent = props.Parent or gui
	if l:IsA("TextLabel") or l:IsA("TextButton") then
		Ui.ink(env, l, "body")
	end
	local text = Instance.new("UITextSizeConstraint")
	text.MinTextSize, text.Parent = Layout.MIN_TEXT, l
	return l
end

local function button(props: { [string]: any }, onTap: () -> ()): any
	local wrap, b = Ui.button(env, { text = props.Text or "", icon = props.icon, onTap = onTap })
	if props.slot then
		Fit.apply(wrap, props.slot, props.i)
	end
	for key, value in props do
		if key ~= "Text" and key ~= "icon" and key ~= "Parent" and key ~= "slot" and key ~= "i" then
			(wrap :: any)[key] = value
		end
	end
	b.TextScaled = true
	wrap.Parent = props.Parent or gui
	local size = Instance.new("UISizeConstraint")
	size.MinSize, size.Parent = Vector2.new(56, 44), wrap -- touch target (Layout.MIN_TOUCH)
	return b
end

local status = label({ slot = Slots.status })
-- Goal rail (#295 part 17) under the status line: the next goal, the longer one and the
-- session goal (Hud.rail of the server's Rules.goals). Bars ease toward live progress,
-- glow past 80% and flash on completion as the next goal slides in.
local rail, slots, goals: any = GoalRail.new(), {}, {}
local glow, flashUntil = Color3.fromHex(Config.theme.accent), {}
for i = 1, GoalRail.MAX_SLOTS do
	local frame = Fit.apply(Instance.new("Frame"), Slots.goals, i)
	frame.BackgroundTransparency, frame.Parent = 0.5, gui
	local fill = Instance.new("Frame")
	fill.Size, fill.BorderSizePixel, fill.BackgroundTransparency = UDim2.fromScale(0, 1), 0, 0.4
	fill.BackgroundColor3, fill.Parent = Color3.fromHex(Config.theme.primary), frame
	local text = -- over the fill
		label({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = frame,
		})
	slots[i] = { frame = frame, fill = fill, text = text, idle = frame.BackgroundColor3 }
end
remotes:WaitForChild("Goals").OnClientEvent:Connect(function(sent)
	goals = sent
end)
task.spawn(function()
	while true do
		local shown = GoalRail.step(rail, Hud.rail(Config, goals), 0.1)
		for i, slot in slots do
			local goal = goals.next and shown[i] -- hidden until a class is picked
			slot.frame.Visible = goal ~= nil
			if goal then
				flashUntil[i] = if goal.effect == "celebrate"
					then os.clock() + 0.6
					else flashUntil[i]
				local lit = goal.effect == "pulse" or os.clock() < (flashUntil[i] or 0)
				slot.text.Text = `{goal.horizon}: {goal.text}`
				slot.fill.Size = UDim2.fromScale(goal.fill, 1)
				slot.frame.BackgroundColor3 = if lit then glow else slot.idle
			end
		end
		task.wait(0.1)
	end
end)

-- Class picker: one big button per class until the server has a class saved.
-- It scrolls, so every 44 pt choice fits a landscape phone too.
local picker = Fit.apply(Instance.new("ScrollingFrame"), Slots.picker)
picker.AutomaticCanvasSize, picker.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
picker.BackgroundTransparency, picker.Parent = 0.3, gui
local column = Instance.new("UIListLayout")
column.Padding, column.SortOrder, column.Parent = UDim.new(0, 4), Enum.SortOrder.LayoutOrder, picker
label({ Text = Hud.TEXT.pick, Size = UDim2.new(1, 0, 0, 32), Parent = picker })
for index, class in Config.classes do
	button({
		Text = class.name,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = index,
		Parent = picker,
	}, function()
		remotes.PickClass:FireServer(class.id)
	end)
end

-- The class ability: a big on-screen button and the Actions binding.
local abilityButton: any
abilityButton = button({
	slot = Slots.ability,
	BackgroundColor3 = Color3.fromHex(Config.theme.primary),
}, function()
	local ability = Hud.ability(Config, player:GetAttribute("Class") or "")
	if ability then
		Feedback.play(gui, "UseAbility", "tap", { target = abilityButton, settings = motion })
		remotes.UseAbility:FireServer(ability.id)
	end
end)

-- Funny fail (#295 game feel): the server says the swing hit thin air, so the hero whiffs.
remotes:WaitForChild("Whiff").OnClientEvent:Connect(function()
	Feedback.play(gui, "Whiff", "fail", { target = abilityButton, settings = motion })
end)

-- Kill combo (#295 momentum) over the pity meter: shown while a chain runs, and it pops as
-- each link lands.
local comboLabel = label({
	Text = "",
	slot = Slots.combo,
	BackgroundTransparency = 0.5,
	Visible = false,
})
player:GetAttributeChangedSignal("Combo"):Connect(function()
	local chain = player:GetAttribute("Combo") or 0
	comboLabel.Visible = chain > 0
	comboLabel.Text =
		string.format(Hud.TEXT.combo, chain, math.round(chain * Combat.COMBO.step * 100))
	if chain > 0 then
		Feedback.play(gui, "Combo", "reward", { target = comboLabel, settings = motion })
	end
end)

-- Drop pity meter (#295 variable rewards) over the ability: dry kills fill it toward a sure drop.
local pityBack = label({
	Text = "",
	slot = Slots.pity,
	BackgroundTransparency = 0.5,
})
local pityFill = Instance.new("Frame")
pityFill.BorderSizePixel, pityFill.BackgroundColor3 = 0, Color3.fromHex(Config.theme.accent)
pityFill.Size, pityFill.Parent = UDim2.fromScale(0, 1), pityBack
local pityText = label({
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 2,
	Parent = pityBack,
})
local function renderPity()
	local every = Config.gear.pity or 8
	local pity = math.min(player:GetAttribute("Pity") or 0, every)
	pityText.Text = string.format(Hud.TEXT.pity, pity, every)
	pityFill.Size = UDim2.fromScale(pity / every, 1)
	-- The meter and the combo share a slot: the combo shows while a chain runs.
	pityBack.Visible = (player:GetAttribute("Class") or "") ~= "" and not comboLabel.Visible
end
player:GetAttributeChangedSignal("Pity"):Connect(renderPity)
player:GetAttributeChangedSignal("Combo"):Connect(renderPity)
player:GetAttributeChangedSignal("Class"):Connect(renderPity)
renderPity()
-- A chain lapses COMBO.window after its last kill: the combo goes and the meter comes back.
player:GetAttributeChangedSignal("ComboUntil"):Connect(function()
	local function lapsed(): boolean
		return (player:GetAttribute("ComboUntil") or 0) <= workspace:GetServerTimeNow()
	end
	local wait = (player:GetAttribute("ComboUntil") or 0) - workspace:GetServerTimeNow()
	task.delay(math.max(0, wait) + 0.1, function()
		if lapsed() then
			comboLabel.Visible = false
			renderPity()
		end
	end)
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
			Feedback.play(gui, "UseAbility", "tap", { target = abilityButton, settings = motion })
			remotes.UseAbility:FireServer(ability.id)
		end
	end)
end

-- Rested XP banked while away (#295 offline reward), beside the panels; the stat buttons and
-- points are in the Stats panel, made below with the others. The odds board shows the
-- published gear drop odds.
local restedLabel = label({ slot = Slots.rested })
local stats: { [string]: any }, pointsLabel: any = {}, nil

local odds = Fit.apply(Instance.new("ScrollingFrame"), Slots.panel)
odds.AutomaticCanvasSize, odds.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
odds.BackgroundTransparency, odds.Visible, odds.Parent = 0.5, false, gui
Instance.new("UIListLayout").Parent = odds
label({ Text = Hud.TEXT.odds, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
for _, row in Odds.rows(Odds.weights(Config.gear.rarities, 1)) do
	label({ Text = row.text, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
end
for _, dungeon in Config.dungeons do -- key runs are paid: show the chest odds too (#93)
	label({ Text = dungeon.name, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
	for _, row in Odds.rows(Odds.weights(Dungeon.chestSpec(Config, dungeon).rarities, 1)) do
		label({ Text = row.text, Size = UDim2.new(1, 0, 0, 32), Parent = odds })
	end
end

local function render()
	local class = player:GetAttribute("Class") or ""
	local level, points = player:GetAttribute("Level") or 1, player:GetAttribute("Points") or 0
	picker.Visible = class == ""
	local xp, toNext = player:GetAttribute("Xp") or 0, player:GetAttribute("XpToNext") or 0
	status.Text = Hud.status(level, xp, toNext, player:GetAttribute("Mana") or 0)
	pointsLabel.Text = Hud.points(points)
	restedLabel.Text = Hud.rested(player:GetAttribute("Rested") or 0)
	restedLabel.Visible = class ~= "" and restedLabel.Text ~= ""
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
for _, attribute in { "Level", "Xp", "Points", "Mana", "Rested", table.unpack(Rules.STATS) } do
	player:GetAttributeChangedSignal(attribute):Connect(render)
end

-- Game feel (#295): every XP gain pops its number, a level-up is a wow. The first readout
-- after joining is the baseline, not a gain.
local seen: { level: number, xp: number }? = nil
local session = { xp = 0, levels = 0, drops = 0 } -- this session's gains, for the summary
local function xpFeedback()
	local level, xp = player:GetAttribute("Level"), player:GetAttribute("Xp")
	if type(level) ~= "number" or type(xp) ~= "number" then
		return
	end
	local gain = if seen then Hud.xpGain(Config, seen.level, seen.xp, level, xp) else 0
	if seen and level > seen.level then
		Feedback.play(gui, "LevelUp", "wow", { target = status, amount = gain, settings = motion })
	elseif gain > 0 then
		Feedback.play(gui, "Xp", "reward", { amount = gain, settings = motion })
	end
	if seen then
		session.xp, session.levels = session.xp + gain, session.levels + level - seen.level
	end
	seen = { level = level, xp = xp }
end
local pending = false
for _, attribute in { "Xp", "Level" } do -- one check per sync, after both are set
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if not pending then
			pending = true
			task.defer(function()
				pending = false
				xpFeedback()
			end)
		end
	end)
end

-- Panels: quest board (opened by the server at the board), party and bag.
local function panel(): ScrollingFrame
	local frame = Fit.apply(Instance.new("ScrollingFrame"), Slots.panel)
	frame.Visible = false
	frame.AutomaticCanvasSize, frame.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
	frame.BackgroundTransparency, frame.Parent = 0.3, gui
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder, layout.Parent =
		UDim.new(0, 4), Enum.SortOrder.LayoutOrder, frame
	return frame
end
local function fill(
	frame: ScrollingFrame,
	rows: { { text: string, action: string?, tap: (() -> ())? } }
)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	button(
		{ Text = Hud.TEXT.close, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 0, Parent = frame },
		function()
			frame.Visible = false
		end
	)
	for order, row in rows do
		local make = if row.tap then button else label
		make(
			{ Text = row.text, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order, Parent = frame },
			row.tap
		)
	end
	frame.Visible = true
end

local boardPanel = panel()
remotes.OpenBoard.OnClientEvent:Connect(function(quests)
	local rows = {}
	for _, quest in Config.quests do
		local text, action = Hud.quest(quest, quests, player:GetAttribute("Level") or 1)
		local intent = if action == Hud.TEXT.take then "AcceptQuest" else "TurnIn"
		table.insert(rows, {
			text = if action then `{action}: {text}` else text,
			tap = if action
				then function()
					remotes[intent]:FireServer(quest.id)
				end
				else nil,
		})
	end
	fill(boardPanel, rows)
end)

local partyPanel = panel()
local inviter: string? = nil
remotes.Invited.OnClientEvent:Connect(function(host)
	inviter = host
end)
local function openParty()
	local rows = {}
	if inviter then
		table.insert(rows, {
			text = `{Hud.TEXT.join}: {inviter}`,
			tap = function()
				remotes.AcceptInvite:FireServer()
				partyPanel.Visible, inviter = false, nil
			end,
		})
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(rows, {
				text = `{Hud.TEXT.invite}: {other.DisplayName}`,
				tap = function()
					remotes.Invite:FireServer(other.UserId)
				end,
			})
		end
	end
	table.insert(rows, {
		text = Hud.TEXT.leave,
		tap = function()
			remotes.LeaveParty:FireServer()
		end,
	})
	fill(partyPanel, rows)
end

local bagPanel = panel()
local inventory = {}
local bagSeen, newGear = false, 0 -- newGear: drops since the bag was last opened (a cue dot)
-- `motion` (the synced settings) is declared with the panel mount above.
remotes.Bag.OnClientEvent:Connect(function(items)
	local gear, kind = Hud.drop(Config, inventory, items)
	if gear and bagSeen then -- a drop: the rarest tier is a wow
		Feedback.play(gui, "Drop", kind, { settings = motion })
		session.drops += 1
		newGear += 1
		-- Reveal card (#295 part 18): rarity-coloured, held longer the rarer the drop.
		local rarities = Config.gear.rarities
		local hold = Accessibility.tween(motion, RewardFx.revealSeconds(rarities, gear.rarity))
		task.delay(hold, function()
			local text = string.format(Hud.TEXT.reveal, gear.rarity, gear.name)
			RewardFx.pop(gui, motion, text, RewardFx.rarityColour(rarities, gear.rarity))
		end)
	end
	inventory, bagSeen = items, true
end)
local function openBag()
	newGear = 0
	local rows = {}
	for uid, item in inventory do
		for _, gear in Config.gear.collectibles do
			if gear.id == item.id then
				table.insert(rows, {
					text = Hud.gear(gear, item.equipped),
					tap = function()
						remotes.Equip:FireServer(uid)
						bagPanel.Visible = false
					end,
				})
			end
		end
	end
	fill(bagPanel, rows)
end

-- Session summary (#295 part 20): what this session earned and the gap to the longer goal,
-- one tap away whenever the player pauses.
local sessionPanel = panel()
local function openSession()
	local text, rows = Hud.TEXT.gains, {}
	local gains =
		{ [text.xp] = session.xp, [text.levels] = session.levels, [text.drops] = session.drops }
	for _, line in SessionHooks.summary(gains, Hud.milestone(goals)) do
		table.insert(rows, { text = line })
	end
	fill(sessionPanel, rows)
end
-- Gear index (#295 part 21): every slot's gear, silhouettes for what the bag lacks, and
-- each slot's completion.
local indexPanel = panel()
local function openIndex()
	local rows = {}
	for _, set in StatusScreens.index(Hud.indexSets(Config), Hud.owned(inventory)) do
		table.insert(
			rows,
			{ text = string.format(Hud.TEXT.indexSet, set.name, set.count, set.percent) }
		)
		for _, entry in set.entries do
			table.insert(
				rows,
				{ text = string.format(Hud.TEXT.indexItem, entry.text, entry.rarity) }
			)
		end
	end
	fill(indexPanel, rows)
end
local function row(order: number, parent: Instance): { [string]: any }
	return { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order, Parent = parent }
end
-- Stats: the points to spend, then a button per stat that spends one.
local statsPanel = panel()
pointsLabel = label(row(0, statsPanel))
for index, stat in Rules.STATS do
	stats[stat] = button(row(index, statsPanel), function()
		remotes.Spend:FireServer(stat, 1)
	end)
end
-- Shop: passes and products. A bought Revive is spent from the same button once down.
local shopPanel = panel()
local store = table.clone(Config.monetization.passes)
table.move(Config.monetization.products, 1, #Config.monetization.products, #store + 1, store)
for index, item in store do
	button(row(index, shopPanel), function()
		if item.perk then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		elseif item.grant.action == "revive" and (player:GetAttribute("Revives") or 0) > 0 then
			remotes.Revive:FireServer()
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	end).Text =
		item.name
end

-- The menu: one button per panel. Every panel starts closed and at most one is open (#722).
local roots: { [string]: any } = {
	board = boardPanel,
	party = partyPanel,
	bag = bagPanel,
	session = sessionPanel,
	index = indexPanel,
	stats = statsPanel,
	shop = shopPanel,
	odds = odds,
	daily = streakPanel.root,
	settings = settingsPanel.root,
	ranks = ranksPanel and ranksPanel.root,
}
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
local function show(frame: GuiObject): () -> ()
	return function()
		frame.Visible = true
	end
end
local menu = {
	{ "party", Hud.TEXT.party, openParty },
	{ "bag", Hud.TEXT.bag, openBag },
	{ "index", Hud.TEXT.index, openIndex },
	{ "session", Hud.TEXT.session, openSession },
	{ "stats", Hud.TEXT.stats, show(statsPanel) },
	{ "shop", Hud.TEXT.shop, show(shopPanel) },
	{ "odds", Hud.TEXT.oddsButton, show(odds) },
	{ "daily", StreakPanel.STRINGS.open, streakPanel.toggle },
	{ "settings", AccessibilityPanel.STRINGS.open, settingsPanel.toggle },
}
if ranksPanel then
	table.insert(menu, { "ranks", LeaderboardPanel.STRINGS.open, ranksPanel.toggle })
end
-- The menu: a top-bar icon per panel (Topbar over the vendored TopbarPlus, MPL-2.0), clear of
-- the HUD and gamepad-selectable; a second tap closes the open panel. Cues on a menu (new
-- gear, stat points, a waiting daily claim) are notices on its icon, never a panel opening.
local cueState, menuCues = Cues.new(), {}
local menus = {}
for _, entry in menu do
	local name, open = entry[1], entry[3]
	table.insert(menus, {
		id = name,
		label = entry[2],
		open = function()
			if roots[name].Visible then
				roots[name].Visible = false
			else
				open()
			end
		end,
	})
end
local topbar = Topbar.mount(
	require(ReplicatedStorage.Vendor.TopbarPlus),
	menus,
	cueState,
	function()
		return menuCues
	end
)
local dailyReady = false
remotes.StreakSync.OnClientEvent:Connect(function(view)
	dailyReady = view.ready == true
end)

local banner = label({ slot = Slots.banner })
task.spawn(function()
	while true do
		banner.Text = Hooks.eventText(workspace:GetServerTimeNow())
		task.wait(1)
	end
end)

-- Other players' Rare-or-better drops, toasted for a few seconds (social proof).
local toast = label({ slot = Slots.toast })
toast.Visible = false
remotes:WaitForChild("RewardToast").OnClientEvent:Connect(function(pull)
	if pull.player ~= player.DisplayName then
		toast.Text = RewardFx.toastText(pull.player, pull.item, pull.rarity)
		toast.TextColor3 = Color3.fromHex(RewardFx.rarityColour(Config.gear.rarities, pull.rarity))
		toast.Visible = true
		task.delay(3, function()
			toast.Visible = false
		end)
	end
end)
-- Return hooks as toasts, never a blocking panel: rested XP banked while away on join, and
-- the daily claim's result (XP paid, or tomorrow's reward once claimed).
-- The banner and toasts share a slot: a toast hides the banner while it shows.
toast:GetPropertyChangedSignal("Visible"):Connect(function()
	banner.Visible = not toast.Visible
end)
local function notice(text: string)
	toast.Text, toast.TextColor3, toast.Visible = text, Color3.new(1, 1, 1), true
	task.delay(4, function()
		if toast.Text == text then
			toast.Visible = false
		end
	end)
end
remotes:WaitForChild("Welcome").OnClientEvent:Connect(function(banked: number)
	if banked > 0 then
		notice(Hud.welcome(banked))
	end
end)
remotes:WaitForChild("DailyResult").OnClientEvent:Connect(function(paid: number, streak: number)
	streakPanel.root.Visible = false -- the claim is done: close Daily so its result shows
	notice(Hooks.dailyText(paid, streak))
end)

bindAbility(player:GetAttribute("Class") or "")
render()
-- Attention cues: at most three marks; the nudge waits for 20 s with no XP or points change
-- (server-confirmed, so it never reads raw input).
local cueFrames: { [string]: GuiObject } = { goal = slots[1].frame }
for _, stat in Rules.STATS do
	cueFrames[stat] = stats[stat]
end
task.spawn(function()
	local marks, lastProgress, synced = {}, "", ""
	while true do
		local now = `{player:GetAttribute("Xp")}:{player:GetAttribute("Points")}`
		Cues.step(cueState, 0.5, now ~= lastProgress)
		lastProgress = now
		for _, mark in marks do
			mark:Destroy()
		end
		table.clear(marks)
		table.clear(menuCues)
		if dailyReady then
			local today = workspace:GetServerTimeNow() // 86400
			table.insert(menuCues, Cues.dot(`daily:{today}`, "daily"))
		end
		for _, cue in
			Hud.cues(Config, Cues, cueState, {
				class = player:GetAttribute("Class") or "",
				points = player:GetAttribute("Points") or 0,
				newGear = newGear,
				goal = goals.next,
			})
		do
			if cueFrames[cue.on] then
				table.insert(marks, Cues.mark(cueFrames[cue.on], cue))
			end
			-- Icon notices get their own ids, one per drop or level, so opening Bag or Stats
			-- dismisses only that notice: never the stat button's mark, never the next one.
			if cue.on == "bag" then
				table.insert(menuCues, Cues.dot(`bag:{session.drops}`, "bag"))
			elseif table.find(Rules.STATS, cue.on) then
				table.insert(menuCues, Cues.dot(`stats:{player:GetAttribute("Level")}`, "stats"))
			end
		end
		-- Re-sync only on a change: TopbarPlus keeps a record per notice it ever made.
		local ids = {}
		for _, cue in menuCues do
			table.insert(ids, cue.id)
		end
		if table.concat(ids, ",") ~= synced then
			synced = table.concat(ids, ",")
			topbar.sync()
		end
		task.wait(0.5)
	end
end)
OnboardingHint.mount(gui, player, Slots.hint.pos[2]) -- first-minute hints, under the goal rail
gui.Parent = player:WaitForChild("PlayerGui")
