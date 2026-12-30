-- Collector client: mobile-first HUD. Scale-based layout, 44px touch targets, thumb-reachable
-- actions along the bottom. Shows server state from View and sends intents only.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Framework.Errors).startLive() -- live error reports (docs/analytics.md)

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Collectibles = require(ReplicatedStorage.Framework.Collectibles)
local Config = require(ReplicatedStorage.Collector.Config)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local GoalRail = require(ReplicatedStorage.Framework.GoalRail)
local LeaderboardPanel = require(ReplicatedStorage.Framework.LeaderboardPanel)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)
local Rebirth = require(ReplicatedStorage.Framework.Rebirth)
local Style = require(ReplicatedStorage.Framework.Style)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local Slots = require(ReplicatedStorage.Collector.Slots)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Ui = require(ReplicatedStorage.Framework.Ui)
local View = require(ReplicatedStorage.Collector.View)
local Visits = require(ReplicatedStorage.Framework.Visits)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local collection = Collectibles.new(Config.collection)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "CollectorUI", false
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

-- One panel at a time (#728): `Panels.exclusive` below closes the rest when one opens.
local roots: { [string]: any } = {}

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340).
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
end)
roots.a11y = AccessibilityPanel.mount(remotes, nil, { gui = gui }).root

-- Leaderboard panel (#327): one tab per configured board; opens by touch or binding.
local boardDefs: { any } = (Config :: any).leaderboards or {} -- games add boards; templates ship none
if #boardDefs > 0 then
	local boards = {}
	for _, def in boardDefs do
		table.insert(boards, { id = def.id, title = def.stat })
	end
	roots.boards = LeaderboardPanel.mount(
		remotes,
		{ boards = boards },
		{ gui = gui, cas = ContextActionService }
	).root
end

local function make(className: string, props: { [string]: any }, parent: Instance): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		-- The audience tier's font and border outline (#208), then the theme's ink and text stroke
		-- (the theme's font is the same preset font).
		(instance :: any).Font = (Enum.Font :: any)[style.font]
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent =
			style.outline, Enum.ApplyStrokeMode.Border, instance
		Ui.ink(env, instance, "body")
	end
	instance.Parent = parent
	return instance
end

local function button(text: string, parent: Instance, onClick: () -> ()): TextButton
	local _, b = Ui.button(env, { text = text, onTap = onClick })
	b.Size, b.TextScaled, b.Parent = UDim2.new(1, 0, 0, 44), true, parent
	return b
end

-- A scrolling list whose rows are rebuilt from a View model, placed at a Slots.luau slot (#728).
local function list(slot: Fit.Slot): ScrollingFrame
	local frame = make("ScrollingFrame", {
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		BackgroundTransparency = 0.5,
	}, gui)
	Fit.apply(frame, slot)
	make("UIListLayout", { Padding = UDim.new(0, 4) }, frame)
	return frame
end
local function fill(
	frame: ScrollingFrame,
	rows: { any },
	onRow: (row: any) -> (),
	muted: (row: any) -> boolean
)
	for _, child in frame:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for _, row in rows do
		local b = button(row.text, frame, function()
			onRow(row)
		end)
		b.AutoButtonColor, b.TextTransparency = not muted(row), if muted(row) then 0.5 else 0
	end
end

local cash, setCash = Ui.pill(env, {})
cash.Parent = gui
Fit.apply(cash, Slots.cash)
local function balance(): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(Config.cash)
	return if value then value.Value else 0
end

-- Goal rail under the cash (the next buy, then the rebirth or the index) (#295 part 17): bars ease toward live progress, glow past 80% and flash when done.
local rail, slots, latest, flashUntil = GoalRail.new(), {}, nil, {}
local glow = Color3.fromRGB(255, 205, 70)
for index = 1, 2 do
	local frame = make("Frame", {
		BackgroundTransparency = 0.5,
	}, gui)
	Fit.apply(frame, Slots.goals, index)
	local meter = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, frame)
	meter.BackgroundColor3 = Color3.fromHex(RewardFx.RANK_COLOURS[2])
	local text = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		TextScaled = true,
		BackgroundTransparency = 1,
	}, frame)
	make("UITextSizeConstraint", { MinTextSize = 14 }, text)
	slots[index] = { frame = frame, meter = meter, text = text, idle = frame.BackgroundColor3 }
end
remotes.GoalSync.OnClientEvent:Connect(function(goals)
	latest = goals
end)
task.spawn(function()
	while true do
		task.wait(0.1)
		local queue = if latest then View.rail(latest, Config.cash) else {}
		for index, shown in GoalRail.step(rail, queue, 0.1) do
			local slot = slots[index]
			flashUntil[index] = if shown.effect == "celebrate"
				then os.clock() + 0.6
				else flashUntil[index]
			local lit = shown.effect == "pulse" or os.clock() < (flashUntil[index] or 0)
			slot.text.Text = `{shown.horizon}: {shown.text}`
			slot.meter.Size = UDim2.fromScale(shown.fill, 1)
			slot.frame.BackgroundColor3 = if lit then glow else slot.idle
		end
	end
end)

-- Offline earnings: a note under the goals for a few seconds after joining.
local awayNote = make("TextLabel", {
	TextScaled = true,
	Visible = false,
}, gui)
Fit.apply(awayNote, Slots.away)
make("UITextSizeConstraint", { MinTextSize = 14 }, awayNote)
remotes.AwaySync.OnClientEvent:Connect(function(amount)
	awayNote.Text, awayNote.Visible = View.away(amount, Config.cash), true
	task.delay(8, function()
		awayNote.Visible = false
	end)
end)

-- Return hooks: the weekend/live event line worded by the server, and the daily streak
-- panel (StreakSync in, ClaimStreak out) from the framework.
local streak = StreakPanel.mount(remotes, nil, { gui = gui })
roots.streak = streak.root
-- Daily rewards are a badge on the Daily button, never a blocking panel (#728): the panel's
-- join auto-open is closed again and the ready claim badges the button instead. A tap on
-- the button (MouseButton1Down runs before Activated's toggle) is the player's own open.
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
local eventLine = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.6,
}, gui)
Fit.apply(eventLine, Slots.event)
make("UITextSizeConstraint", { MinTextSize = 14 }, eventLine)
local function refreshEvent()
	eventLine.Text = player:GetAttribute("Event") or ""
	eventLine.Visible = eventLine.Text ~= ""
end
player:GetAttributeChangedSignal("Event"):Connect(refreshEvent)
refreshEvent()

local beltList = list(Slots.belt)
local mineList = list(Slots.mine) -- below StreakButton
local grabList = list(Slots.grab)

local items, tradeState = {}, nil
local tradePanel, tradeBody, tradeClose = Ui.panel(env, { title = "Trade" })
tradePanel.Visible, tradePanel.Parent = false, gui
Fit.apply(tradePanel, Slots.trade)
roots.trade = tradePanel
tradeClose.Activated:Connect(function()
	tradePanel.Visible = false
end)
make("UIListLayout", { Padding = UDim.new(0, 4) }, tradeBody)
local theirsLabel =
	make("TextLabel", { Size = UDim2.new(1, 0, 0, 44), TextScaled = true }, tradeBody)
local offerList = make("ScrollingFrame", {
	Size = UDim2.fromScale(1, 0.5),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
}, tradeBody)
make("UIListLayout", { Padding = UDim.new(0, 4) }, offerList)
local confirm = button("Confirm", tradeBody, function()
	remotes.TradeConfirm:FireServer()
end)
button("Cancel", tradeBody, function()
	remotes.TradeCancel:FireServer()
end)

-- Rebuilds the trade panel from the server's state; tapping a character changes the offer.
local function showTrade()
	tradePanel.Visible = tradeState ~= nil
	if not tradeState then
		return
	end
	local panel = View.trade(collection, items, tradeState)
	theirsLabel.Text = `They offer: {if panel.theirs == "" then "nothing yet" else panel.theirs}`
	confirm.Text = panel.status
	fill(offerList, panel.mine, function(row)
		remotes.TradeOffer:FireServer(View.toggle(tradeState.mine, row.uid))
	end, function(row)
		return not row.offered
	end)
end
remotes.TradeSync.OnClientEvent:Connect(function(state)
	tradeState = state
	showTrade()
end)

remotes.InventorySync.OnClientEvent:Connect(function(synced)
	items = synced or {}
	showTrade()
	fill(mineList, View.inventory(collection, items), function(row)
		remotes.Place:FireServer(row.uid, not row.placed)
	end, function(row)
		return not row.placed
	end)
end)

remotes.WorldSync.OnClientEvent:Connect(function(world)
	setCash(balance())
	local rows =
		View.belt(collection, world.belt, world.now, balance(), player:GetAttribute("Rebirths"))
	fill(beltList, rows, function(row)
		remotes.Buy:FireServer(row.uid)
	end, function(row)
		return not row.canBuy
	end)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local at = root
		and View.baseAt(
			world.bases,
			tostring(player.UserId),
			root.Position.X,
			root.Position.Z,
			Config.steal.range
		)
	fill(grabList, if at then View.grabbable(collection, world.bases[at]) else {}, function(row)
		remotes.Grab:FireServer(tonumber(at), row.uid)
	end, function()
		return false
	end)
	grabList.Visible = at ~= nil
end)

-- Thumb-zone actions: lock your base, deliver what you carry, tag a thief, ask to trade.
local bar = make("Frame", {
	BackgroundTransparency = 1,
}, gui)
Fit.apply(bar, Slots.bar)
make(
	"UIGridLayout",
	{ CellSize = UDim2.new(1 / 5, -8, 1, 0), CellPadding = UDim2.fromOffset(8, 0) },
	bar
)
button("Lock base", bar, function()
	remotes.Lock:FireServer()
end)
button("Deliver", bar, function()
	remotes.Deliver:FireServer()
end)
local function nearby(range: number): { number }
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local others = {}
	for _, other in Players:GetPlayers() do
		local theirs = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other ~= player and root and theirs then
			local offset = theirs.Position - root.Position
			table.insert(
				others,
				{ userId = other.UserId, offset = { offset.X, offset.Y, offset.Z } }
			)
		end
	end
	return View.inReach(others, range)
end
button("Tag thief", bar, function()
	-- The server tags only a thief carrying one of this player's characters.
	for _, userId in nearby(Config.steal.tagRange) do
		remotes.Tag:FireServer(userId)
	end
end)
-- Rebirth: the server checks the cost and that no trade or steal is under way.
local function rebirthLabel(): string
	local cost = Rebirth.cost(Config.rebirth, player:GetAttribute("Rebirths") or 0)
	return View.rebirth(cost, Config.rebirth.currency)
end
local rebirth = button(rebirthLabel(), bar, function()
	remotes.Rebirth:FireServer()
end)
player:GetAttributeChangedSignal("Rebirths"):Connect(function()
	rebirth.Text = rebirthLabel()
end)
button("Trade", bar, function()
	local userId = nearby(Config.steal.range)[1] -- the other player must ask back
	if userId then
		remotes.TradeAsk:FireServer(userId)
	end
end)

-- Social proof (#295): someone's Rare-or-rarer catch, as a rarity-coloured toast for 4 s.
local toast = make("TextLabel", {
	TextScaled = true,
	BackgroundTransparency = 0.3,
	Visible = false,
}, gui)
Fit.apply(toast, Slots.toast)
make("UITextSizeConstraint", { MinTextSize = 14 }, toast)
local shown = 0
remotes.RewardToast.OnClientEvent:Connect(function(event)
	shown += 1
	local mine = shown
	toast.Text = RewardFx.toastText(event.player, event.item, event.rarity)
	toast.TextColor3 =
		Color3.fromHex(RewardFx.rarityColour(Config.collection.rarities, event.rarity))
	toast.Visible = true
	task.delay(4, function()
		toast.Visible = toast.Visible and mine ~= shown -- a newer toast keeps its own timer
	end)
end)

-- Game feel (#295): every server-confirmed moment answers with Feedback (kind from View.fx).
remotes.Fx.OnClientEvent:Connect(function(action: string, id: string?)
	local kind = View.fx(collection, action, id) :: any
	if action == "Grab" then
		Feedback.play(gui, "Grab", kind, { target = grabList, settings = settings })
	elseif action == "Deliver" then
		Feedback.play(gui, "Deliver", kind, { target = mineList, settings = settings })
	elseif action == "Steal" then
		Feedback.play(gui, "Steal", kind, { target = mineList, settings = settings })
	elseif action == "Buy" then
		Feedback.play(gui, "Buy", kind, { target = mineList, settings = settings })
	elseif action == "Tag" or action == "Tagged" then
		Feedback.play(gui, "Tag", kind, { target = bar, settings = settings })
	elseif action == "Rebirth" then
		Feedback.play(gui, "Rebirth", kind, { target = cash, settings = settings })
	elseif action == "Raspberry" then -- funny fail: tapped a goofball you can't afford yet
		Feedback.play(gui, "Raspberry", "fail", { target = beltList, settings = settings })
	end
end)

-- Visits: hop to the next base whose host lets you in; choose who may visit yours.
local visitBar = make("Frame", {
	BackgroundTransparency = 1,
}, gui)
Fit.apply(visitBar, Slots.visitBar)
make(
	"UIGridLayout",
	{ CellSize = UDim2.new(0.5, -8, 1, 0), CellPadding = UDim2.fromOffset(8, 0) },
	visitBar
)
local lastHost: number? = nil
local function visit()
	local userIds = {}
	for _, other in Players:GetPlayers() do
		table.insert(userIds, other.UserId)
	end
	lastHost = Visits.nextHost(userIds, player.UserId, lastHost)
	if lastHost then
		remotes.Visit:FireServer(lastHost) -- the server checks the host's setting
	end
end
button(View.VISIT.visit, visitBar, visit)
Actions.bind(game:GetService("ContextActionService"), "Visit", {
	title = View.VISIT.visit,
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
local settingButton = button(View.VISIT.setting[visitSetting()], visitBar, function()
	remotes.VisitSetting:FireServer(Visits.nextSetting(visitSetting()))
end)
player:GetAttributeChangedSignal("Visits"):Connect(function()
	settingButton.Text = View.VISIT.setting[visitSetting()]
end)

OnboardingHint.mount(gui, player, 0.6) -- first-minute hints, below the lists
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
gui.Parent = player:WaitForChild("PlayerGui")
