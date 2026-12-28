-- Simulator client: mobile-first UI. Scale-based layout, thumb-reachable buttons along the
-- bottom, text that scales. Shows server state and sends intents only.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Sfx = require(ReplicatedStorage.Framework.Sfx)
local AccessibilityPanel = require(ReplicatedStorage.Framework.AccessibilityPanel)
local Collectibles = require(ReplicatedStorage.Framework.Collectibles)
local Config = require(ReplicatedStorage.Simulator.Config)
local DailySpin = require(ReplicatedStorage.Framework.DailySpin)
local Cues = require(ReplicatedStorage.Framework.Cues)
local DevOverlay = require(ReplicatedStorage.Framework.DevOverlay)
local Device = require(ReplicatedStorage.Framework.device.Device)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local GoalRail = require(ReplicatedStorage.Framework.GoalRail)
local EventEgg = require(ReplicatedStorage.Simulator.EventEgg)
local EventKites = require(ReplicatedStorage.Simulator.EventKites)
local Gust = require(ReplicatedStorage.Simulator.Gust)
local LiveEvents = require(ReplicatedStorage.Framework.LiveEvents)
local MinigameSession = require(ReplicatedStorage.Simulator.MinigameSession)
local Odds = require(ReplicatedStorage.Framework.Odds)
local OnboardingHint = require(ReplicatedStorage.Framework.OnboardingHint)
local Panels = require(ReplicatedStorage.Framework.Panels)
local PaperUi = require(ReplicatedStorage.Framework.PaperUi)
local RandomPolicy = require(ReplicatedStorage.Framework.RandomPolicy)
local RebirthPerks = require(ReplicatedStorage.Simulator.RebirthPerks)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)
local StatusScreens = require(ReplicatedStorage.Framework.StatusScreens)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local SkyJourney = require(ReplicatedStorage.Simulator.SkyJourney)
local SkyRings = require(ReplicatedStorage.Simulator.SkyRings)
local Slots = require(ReplicatedStorage.Simulator.Slots)
local Space = require(ReplicatedStorage.Simulator.Space)
local TangleDuel = require(ReplicatedStorage.Simulator.TangleDuel)
local Workshop = require(ReplicatedStorage.Simulator.Workshop)
local SessionHooks = require(ReplicatedStorage.Framework.SessionHooks)
local Style = require(ReplicatedStorage.Framework.Style)
local StreakPanel = require(ReplicatedStorage.Framework.StreakPanel)
local Theme = require(ReplicatedStorage.Framework.Theme)
local Topbar = require(ReplicatedStorage.Framework.Topbar)
local Ui = require(ReplicatedStorage.Framework.Ui)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
-- Landscape only, turning with the device (shared/Orientation): the HUD is laid out for it.
if require(ReplicatedStorage.Simulator.Orientation) == "landscape" then
	player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end

-- Kite strings and tail streamers in every place, the AFK and dune ones too (#1143).
require(script.KiteWorld).mount(Device)

-- Kite Rush AFK (#972): when spec publish.afkPlaceId names this place the client runs the
-- island HUD and returns — the main game's panels, remotes and loops stay off.
if Config.publish and (Config.publish :: any).afkPlaceId == game.PlaceId then
	require(script.AfkHud).start({
		config = Config,
		rules = Rules,
		slots = Slots,
		rbx = {
			Instance = Instance,
			UDim2 = UDim2,
			UDim = UDim,
			Vector2 = Vector2,
			Color3 = Color3,
			Enum = Enum,
		},
		player = player,
		remotes = remotes,
		into = player:WaitForChild("PlayerGui"),
		onAttr = function(who, attr, fn)
			who:GetAttributeChangedSignal(attr):Connect(fn)
		end,
		bind = function(b, fn)
			b.Activated:Connect(fn)
		end,
		fit = function(node, at, i)
			Fit.apply(node, at, i)
		end,
		ui = require(script.AfkUi).env, -- the island's own Motion gate and FxPool (#1190)
	})
	return
end

-- The Spice-Breeze Awakening (#1017): when publish.eventPlaceIds.dune names this place (read
-- untyped: the CI stub Config lacks it) the client runs the dune HUD and returns.
if
	Rules.eventView(Config, "dune")
	and game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")
then
	require(script.DuneClient).start(player, remotes) -- the HUD, cards, shop and the Wurm
	task.spawn(require(script.Cutscenes).mount, { remotes = remotes }) -- the Wurm's breach (#1216)
	-- Mesa chests glow while full (#1143): a lease-only pool, the same Highlight budget.
	local still = {
		enabled = function()
			return false
		end,
	}
	require(script.WorldGlow).mount(
		require(script.ui.FxPool).new({ Instance = Instance, motion = still })
	)
	return
end

-- The #1133 layers (Background / HUD / Panels / FX / Transition), handed out as env.layers.
local Counter = require(script.ui.Counter)
local PaperPanel = require(script.ui.PaperPanel)
local layers = require(script.ui.Layers).new({
	Instance = Instance,
	Enum = Enum,
	guiService = game:GetService("GuiService"),
	stage = function(hud) -- #1198: the HUD's big-screen box, scaled by Layout.scale
		return require(script.ui.Stage).mount({
			Instance = Instance,
			UDim2 = UDim2,
			Vector2 = Vector2,
			fit = require(ReplicatedStorage.Simulator.Stage).fit,
			scale = require(ReplicatedStorage.Simulator.Stage).scale, -- the phone layout, scaled
		}, hud)
	end,
})
local gui = layers.get("HUD") -- the Stage box (#1198), clear of notches and the top bar
local style = Style.forAudience(Config.style, Config.audience) -- fonts and outlines (#208)
-- The #778 look: Ui primitives on the spec palette's theme, white text on a dark stroke, and a
-- colour per job so the HUD reads at a glance (Train yellow, Shop green, Critters pink...).
local palette: Theme.Palette = {
	primary = (Config :: any).theme and (Config :: any).theme.primary or "#4dabf7",
	accent = (Config :: any).theme and (Config :: any).theme.accent or "#ffd43b",
}
-- The player's Accessibility settings (synced below); Ui reads reducedMotion live (#778).
local settings = Accessibility.defaults()
-- The #1132 UI contract: one Motion gate and one FxPool for every client/ui module, handed out
-- as env.motion and env.fx (one main-chunk local: the chunk is near Luau's 200, see #1157).
local motion = require(script.ui.Motion).new({
	tweens = game:GetService("TweenService"),
	TweenInfo = TweenInfo,
	Enum = Enum,
	Instance = Instance,
	Spring = require(ReplicatedStorage.Framework.Spring),
	reducedMotion = function()
		return game:GetService("GuiService").ReducedMotionEnabled or settings.reducedMotion
	end,
	onStep = function(fn)
		local c = game:GetService("RunService").PreRender:Connect(fn)
		return function()
			c:Disconnect()
		end
	end,
})
-- Space islands (#977): while the root is at island height the sky goes starry, and on a
-- `lowGravity` island (Moon Bounce House) gravity drops — per player, client-side.
if Space.islands(Config)[1] then
	require(script.SpaceSky).start({
		config = Config,
		space = Space,
		lighting = game:GetService("Lighting"),
		skyParent = game:GetService("Lighting"),
		workspace = workspace,
		player = player,
		rbx = { Instance = Instance, Color3 = Color3 },
		onStep = function(fn)
			game:GetService("RunService").Heartbeat:Connect(fn)
		end,
		set = function(lighting, goal) -- eased on Motion's grade timing (#1142)
			return motion.tween(lighting, "grade", goal)
		end,
	})
end

local env = {
	rbx = {
		Instance = Instance,
		Vector2 = Vector2,
		UDim2 = UDim2,
		UDim = UDim,
		Color3 = Color3,
		Enum = Enum,
		TweenInfo = TweenInfo,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
		Font = Font,
		Rect = Rect, -- PaperPanel's 9-slice SliceCenter
		NumberSequence = NumberSequence, -- PaperPanel's fibre gradient
		NumberSequenceKeypoint = NumberSequenceKeypoint,
		Vector3 = Vector3, -- GateCard's card offset and confetti fall (#1193)
		CFrame = CFrame, -- world-anchored clients: DefenceDrones' seam poses (#1611)
		NumberRange = NumberRange, -- GateCard's confetti lifetime and speed
	},
	theme = Theme.fromSpec(palette, style),
	tweens = game:GetService("TweenService"),
	reducedMotion = function() -- the Motion gate: reduced motion (device or setting) or Lite
		return not motion.enabled()
	end,
	motion = motion,
	layers = layers,
	levelUp = nil :: any, -- the #1185 celebration's asked() and climb(), set where it mounts
	levelBar = nil :: any, -- client/ui/LevelBar on Kite Rush's level bar: its levelled() stamp (#1139)
	welcome = nil :: any, -- the #1187 welcome-back card's Hooks kinds, set where it mounts
	tapWind = nil :: any, -- client/ui/TapWind, mounted once Train exists (#1137)
	comboMeter = nil :: any, -- client/ui/ComboMeter beside Train: set() and tapped() (#1203)
	coinFly = nil :: any, -- client/ui/CoinFly: rewards fly into their counter (#1138)
	idle = nil :: any, -- client/ui/IdleMotion: quiet sway, bob and shine (#1144)
	critters = nil :: any, -- the Critters menu button, for the tour's hand (#1213)
	access = nil :: any, -- the Settings card and its Effects row, mounted below (#1146)
	effectsRow = nil :: any,
	settingsPanel = nil :: any, -- the Settings card's sliders and reset action (#1567)
	rarityCue = nil :: any, -- client/ui/RarityCue: colour-blind rarity patterns and icons (#1196)
	textSizer = nil :: any, -- client/ui/TextSizer: the Text size setting on every label (#1196)
	kiteRows = nil :: any, -- client/ui/KiteRows: the kite views in the Settings card (#1170)
	stack = nil :: any, -- the right-hand action stack's add(name, text, open) (#1206)
	rebirthGlow = nil :: any, -- Rebirth's tile fill and ready glow (#1206)
	rebirthFold = nil :: any, -- the #1145 rebirth ceremony's asked() and climb(), set where it mounts
	zoneHud = nil :: any, -- client/ui/ZoneHud: HUD accents per zone, add(instance, prop, role)
	zoneRoute = nil :: any, -- Kite Rush's zone bar as a kite route (#1205): (balance) -> ()
	openJourney = nil :: any, -- opens the Journey zone map, set where the stack's tile mounts
	-- The one camera owner (#1142): every lane's FOV punch and shake goes through env.camera.
	camera = require(script.ui.CameraFx).new({
		motion = motion,
		camera = function()
			return workspace.CurrentCamera
		end,
		bind = function(name, fn)
			game:GetService("RunService")
				:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, fn)
		end,
		unbind = function(name)
			game:GetService("RunService"):UnbindFromRenderStep(name)
		end,
		noise = math.noise,
		angles = CFrame.Angles,
	}),
	shop = nil :: any, -- client/ui/ShopPanel and ShopCard: the tabbed Shop (#1176)
	shopCards = nil :: any,
	fx = require(script.ui.FxPool).new({
		Instance = Instance,
		motion = motion,
		rbx = {
			UDim2 = UDim2,
			Vector2 = Vector2,
			Vector3 = Vector3,
			Color3 = Color3,
			Enum = Enum,
			Font = Font,
		},
		theme = require(ReplicatedStorage.Simulator.Theme),
		billboards = player:WaitForChild("PlayerGui"),
		layer = function() -- the #1133 FX layer: the HUD's coordinates, drawn above the panels
			return layers.get("FX")
		end,
		delay = task.delay,
	}),
	kite = require(script.KiteWorld).use(motion), -- env.kite.tug(0..1) on a tap (#1137)
	-- Kites in the way fade, and the saved kite views apply, locally only (#1170).
	kiteFade = require(script.KiteFade).mount({
		view = require(ReplicatedStorage.Simulator.KiteView),
		players = Players,
		workspace = workspace,
		gui = game:GetService("GuiService"),
		onStep = function(fn)
			game:GetService("RunService").PreRender:Connect(fn)
		end,
		paint = require(script.KitePaint).new(NumberSequence, NumberSequenceKeypoint),
	}),
}
-- Ambient wind motes drift past on the wind (#1143); juice, so Motion and low end stop them.
require(script.WindMotes).mount(motion, Device)
require(script.MeadowSway).mount(motion, Device) -- the grass and flowers lean in the wind (#1217)
-- The server's waterfall spray follows the same gate (#1569).
require(script.WorldFx).mount(
	motion,
	Device,
	game:GetService("CollectionService"),
	game:GetService("RunService").PreRender
)
-- Glows on rare critters and claimable chests (#1143), on FxPool's five Highlights.
require(script.WorldGlow).mount(env.fx)
-- Sky-zone transitions (#1142): a torn-paper title card, an FOV punch and the sky grade.
game:GetService("RunService").Heartbeat:Connect(require(script.ui.ZoneTransition).new({
	motion = motion,
	camera = env.camera,
	layer = layers.get("Transition"),
	sky = require(ReplicatedStorage.Simulator.SkyBands),
	config = Config,
	lighting = game:GetService("Lighting"),
	tokens = require(ReplicatedStorage.Simulator.Theme),
	phone = function()
		return Device.read().smallScreen
	end,
	place = function(card)
		Fit.apply(card, Slots.zoneCard)
	end,
	position = function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return root and root.Position
	end,
	pads = require(ReplicatedStorage.Simulator.SkyBands).pads(workspace:GetAttributes()),
	delay = task.delay,
	rbx = env.rbx,
}).step)
-- Paper nameplates over following critters, and your critters' hover bob (#1192).
require(script.CritterNameplates).mount(motion, Device)
require(script.CharacterPose).mount(motion, Device) -- hold, pull, glide, flare, celebrate (#1217)
require(script.TextInk).mount(Players.LocalPlayer:WaitForChild("PlayerGui")) -- no thick black text
-- Kite Rush's paper-craft skin (#852 C, take two — the #962 playtest lessons): menu cards are
-- torn-paper sails that hang STRAIGHT (no tilt, no sway — motion never sits on a text-bearing
-- card), the menu column's buttons fly as kite diamonds with their labels in the strip below,
-- and the level bar is a bow tail under its text line. On when the game ships KiteTiers.
local kiteModule = ReplicatedStorage.Simulator:FindFirstChild("KiteTiers")
local sways: { (number, number) -> () } = {}
local KITE_SLOTS = {}
if kiteModule then
	for _, s in { Slots.shopButton, Slots.petsButton, Slots.sessionButton, Slots.perksButton } do
		KITE_SLOTS[s] = true
	end
end
local HUE = {
	train = palette.accent,
	shop = "#51e06b",
	pets = "#ff6fae",
	goals = "#ff9a2e",
	spin = "#9b7bff",
	rebirth = "#ff5c5c",
	egg = "#2fd4ee",
	zone = "#5cbcff",
	locked = "#a3acb5",
	perks = "#12b886",
}
-- Repaint a Ui button in one colour family. Ui.face's white-to-grey gradient gives the
-- lighter top; a coloured gradient would tint the white text too, so only the fill changes.
local function paint(b: GuiButton, hex: string)
	b.BackgroundColor3 = Color3.fromHex(Theme.lift(hex, 0.12))
end

-- Accessibility settings: the panel mounts on the shared remotes; syncs update `settings`,
-- which Feedback plays honour (#340). Every Feedback.play here is quiet: its stock
-- electronic-ping preset was the beep players hated; the game's own cues carry the sound.
remotes:WaitForChild("SetAccessibility")
local accessibilitySync = remotes:WaitForChild("AccessibilitySync") :: RemoteEvent
-- Sound cues from the game's sfx_ ids, muted by the Sound effects setting.
local sfx = Sfx.new({ Instance = Instance }, game:GetService("SoundService"), function()
	return settings
end)
local applyHints = function() end -- set once the goal rail and hint exist
-- The one AccessibilitySync listener (a join push queued before we connect reaches only the
-- first): it hands each sync to the panel rows and the Effects row too (#1146).
accessibilitySync.OnClientEvent:Connect(function(next)
	settings = next
	sfx.sync()
	applyHints()
	env.kiteFade.apply(next)
	if env.effectsRow then -- mounted just below, which catches up on a sync that beat it
		env.access.sync(next)
		env.effectsRow.apply(next)
		env.settingsPanel.apply(next) -- #1567: the sliders echo the saved volumes
		env.rarityCue.set(next.rarityCues)
		env.textSizer.apply(next.textScale)
		env.kiteRows.apply(next)
	end
end)
do -- the Settings card, with the colour-blind cues row (#1196); a block keeps `host` scoped
	local host = { gui = gui.Parent, cas = ContextActionService, menu = true, cues = true }
	env.access = AccessibilityPanel.mount(remotes, nil, host)
end
local access = env.access
-- Effects: Auto / Full / Lite in the Settings card, resolved into Motion.setLite (#1146).
env.effectsRow = require(script.ui.EffectsRow).mount({
	parent = access.root,
	remotes = remotes,
	effects = require(ReplicatedStorage.Simulator.Effects),
	motion = motion,
	theme = require(ReplicatedStorage.Simulator.Theme),
	rbx = { Instance = Instance, Enum = Enum, Font = Font, UDim2 = UDim2, Vector2 = Vector2 },
	quality = UserSettings():GetService("UserGameSettings"),
})
-- Text size: every HUD and panel label grows with the setting (#1196).
env.textSizer = require(script.ui.TextSizer).mount({
	roots = { gui, layers.get("Panels") },
	skip = access.root,
	rules = require(ReplicatedStorage.Simulator.TextScale),
	Instance = Instance,
	defer = task.defer,
})
-- Other kites / My kite in the same card, saved the same way; KiteFade draws them (#1170).
env.kiteRows = require(script.ui.KiteRows).mount({
	parent = access.root,
	remotes = remotes,
	view = require(ReplicatedStorage.Simulator.KiteView),
	motion = motion,
	theme = require(ReplicatedStorage.Simulator.Theme),
	rbx = { Instance = Instance, Enum = Enum, Font = Font, UDim2 = UDim2, Vector2 = Vector2 },
})
-- Colour-blind cues: a pattern and an icon on every critter's rarity chip, saved (#1196).
env.rarityCue = require(script.ui.RarityCue).new({
	rbx = env.rbx,
	motion = motion,
	theme = require(ReplicatedStorage.Simulator.Theme),
	rules = require(ReplicatedStorage.Simulator.RarityCues),
	rarities = Config.collection.rarities,
})
access.sync(settings)
env.effectsRow.apply(settings)
-- Settings controls (#1567): volume sliders and reset camera ride the same
-- SetAccessibility intent; the sync echo above keeps them honest. env.rbx carries every
-- global the rows read; a gamepad lands on the first control when the card opens (below).
env.settingsPanel = require(script.ui.SettingsPanel).mount({
	parent = access.root,
	rbx = env.rbx,
	theme = require(ReplicatedStorage.Simulator.Theme),
	phone = Device.read().smallScreen,
	uis = game:GetService("UserInputService"),
	send = function(key: string, value: any)
		remotes.SetAccessibility:FireServer(key, value)
	end,
	resetCamera = function() -- back to the default follow camera
		local cam, char = workspace.CurrentCamera, player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if cam and humanoid then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = humanoid
		end
	end,
})
env.settingsPanel.apply(settings)
env.textSizer.apply(settings.textScale)
env.rarityCue.set(settings.rarityCues)
env.kiteRows.apply(settings)
-- Feedback's bursts spend FxPool's particle budget; its punch and bounce follow Motion (#1146).
Feedback.use({ particles = env.fx.particles, enabled = motion.enabled })

-- A light breeze flutters the menu kites on their strings; a rising GustCombo stiffens it.
-- Only decorative pieces register — cards never sway. Reduced motion freezes them still.
if kiteModule then
	game:GetService("RunService").RenderStepped:Connect(function()
		if not motion.enabled() then -- reduced motion or Effects: Lite (#1146)
			return
		end
		local wind = math.clamp(0.35 + (player:GetAttribute("GustCombo") or 0) / 24, 0, 1)
		for _, sway in sways do
			sway(os.clock(), wind)
		end
	end)
end

-- Every HUD element sits at a Slots.luau slot (device/Fit), so the layout check sees it.
local function make(
	className: string,
	props: { [string]: any },
	parent: Instance,
	slot: Fit.Slot?,
	i: number?
): any
	local instance = Instance.new(className)
	if slot then
		Fit.apply(instance, slot, i)
	end
	for key, value in props do
		(instance :: any)[key] = value
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		if instance:IsA("TextLabel") then
			(instance :: any).BackgroundTransparency = 1
		end
		Ui.ink(env, instance, "body")
	end
	instance.Parent = parent
	return instance
end

-- A coloured Ui button at a slot, or a 44 pt row in a panel's list.
require(script.ui.CloseStyle).watch(Players.LocalPlayer:WaitForChild("PlayerGui")) -- one X style everywhere

local function button(
	text: string,
	at: Fit.Slot | Instance,
	onClick: () -> (),
	hue: string?,
	silent: boolean? -- no click sound: for a button pressed many times a second (Train)
): TextButton
	local slot = if typeof(at) == "Instance" then nil else at
	local parent = if typeof(at) == "Instance" then at else gui
	local flies = slot and KITE_SLOTS[slot]
	local tap = function()
		if not silent then -- a kite crinkles like paper once the game has the cue (#1136)
			sfx.play(
				if flies
					then require(ReplicatedStorage.Simulator.KiteSail).cue(sfx.has)
					else "click"
			)
		end
		onClick()
	end
	-- Menu-block slots are coloured tiles like the right-hand column's (Persia, 12-26: one style
	-- for every HUD button); every other button stays a Ui pill.
	local wrap, b, kite, art
	if flies then
		local read = Device.read()
		local t = require(script.ui.ActionTile).new({
			rbx = env.rbx,
			motion = motion,
			theme = require(ReplicatedStorage.Simulator.Theme),
			icons = require(ReplicatedStorage.Simulator.Icons),
			iconArt = require(script.ui.IconArt),
			rules = setmetatable(
				{ ORDER = { "shop", "index", "session", "perks" } },
				{ __index = require(ReplicatedStorage.Simulator.ActionStack) }
			),
			minText = require(ReplicatedStorage.Framework.device.Layout).PRESETS[read.preset].minText,
			phone = read.smallScreen,
		}, require(script.ui.MenuIcons).key(Slots, slot) or "shop", text, tap)
		wrap, b, kite = t.wrap, t.button, true
	else
		wrap, b = Ui.button(env, { text = text, onTap = tap })
	end
	b.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 28, MinTextSize = 14 }, b)
	if slot then
		Fit.apply(wrap, slot)
	else
		wrap.Size = UDim2.new(1, 0, 0, 48)
	end
	-- Touch-target minimum; on a big screen a slot button stops growing at a menu-button size
	-- (Train a bit bigger), so the Scale slots that fit a phone don't turn chunky on a laptop.
	local max = if not slot
		then Vector2.new(math.huge, math.huge)
		elseif silent then Vector2.new(280, 76)
		else Vector2.new(170, 50)
	make("UISizeConstraint", { MinSize = Vector2.new(56, 44), MaxSize = max }, wrap)
	if not kite then
		paint(b, hue or HUE.zone)
	end
	if silent then -- Train in the tiles' build: no drop sheet or shine (Persia, 12-27)
		for _, c in wrap:GetChildren() do
			if c:IsA("Frame") and c ~= b and c.Name ~= "Icon" then
				c.Visible = false
			end
		end
		local shine = b:FindFirstChild("Shine")
		if shine then
			shine.Visible = false
		end
		b.Position, b.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1) -- device-check: ignore (fills its slot)
		b.BackgroundColor3 = Color3.fromHex("#ffc21f")
		for _, c in b:GetChildren() do
			if c:IsA("UICorner") then
				c.CornerRadius = UDim.new(0, 8)
			elseif c:IsA("UIGradient") then
				c.Rotation, c.Transparency = 90, NumberSequence.new(0)
				c.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(222, 222, 230))
			elseif c:IsA("UIStroke") then
				local edge = c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border
				c.Color, c.Thickness, c.Transparency =
					Color3.fromHex("#1e223c"), if edge then 2.5 else 2, 0
			end
		end
		b.TextColor3 = Color3.new(1, 1, 1)
	end
	local MenuIcons = require(script.ui.MenuIcons) -- #1194: the button's paper-cut medallion
	local iconName = slot and not flies and MenuIcons.key(Slots, slot)
	if iconName then
		local icon = MenuIcons.attach({
			rbx = env.rbx,
			iconArt = require(script.ui.IconArt),
			icons = require(ReplicatedStorage.Simulator.Icons),
			art = {
				rbx = env.rbx,
				motion = motion,
				theme = require(ReplicatedStorage.Simulator.Theme),
			},
		}, { wrap = art or wrap, button = b, kite = kite, name = iconName })
		if not silent then -- Train's taps get TapWind's juice, not a wobble per tap
			b.Activated:Connect(icon.bump)
		end
	end
	wrap.Parent = parent
	return b
end

do -- the right-hand action stack (#1206): Rebirth, Quests and Journey as paper tiles
	local tap = remotes:WaitForChild("StackTap") :: RemoteEvent
	local read = Device.read()
	local tile =
		{ rbx = env.rbx, motion = motion, theme = require(ReplicatedStorage.Simulator.Theme) }
	tile.icons, tile.iconArt =
		require(ReplicatedStorage.Simulator.Icons), require(script.ui.IconArt)
	tile.rules, tile.phone = require(ReplicatedStorage.Simulator.ActionStack), read.smallScreen
	tile.minText = require(ReplicatedStorage.Framework.device.Layout).PRESETS[read.preset].minText
	local view = require(script.ui.ActionStack).mount({
		tile = tile,
		parent = gui,
		place = function(block)
			Fit.apply(block, Slots.actionStack)
		end,
		watch = function(block, fn)
			return block:GetPropertyChangedSignal("AbsoluteSize"):Connect(fn)
		end,
		scale = function() -- the Stage box's UIScale (client/ui/Stage)
			local ui = gui:FindFirstChildOfClass("UIScale")
			return if ui then ui.Scale else 1
		end,
	})
	env.stack = function(name: string, text: string, open: () -> ())
		return view.add(name, text, function()
			sfx.play("click")
			tap:FireServer(name) -- analytics only (server/StackTaps)
			open()
		end)
	end
end

-- Framework widgets (daily streak, settings, hints) mount plain; dress them once in the
-- same look: a dark card, solid coloured buttons, white text, fixed-height rows.
local function dress(root: GuiObject, hue: string, row: number?)
	local function one(node: Instance)
		local up: Instance? = node
		while up and up ~= root do
			if up:GetAttribute("OwnArt") then
				return -- a component that draws its own art (the streak calendar, #1183)
			end
			up = up.Parent
		end
		if node:FindFirstAncestor("Roulette") then
			return -- the prize wheel (#1182) keeps its own paper look
		elseif node:IsA("TextButton") then
			node.BackgroundColor3, node.BackgroundTransparency = Color3.fromHex(hue), 0
			node.AutoButtonColor, node.BorderSizePixel = true, 0
			Ui.ink(env, node, "body")
			if not node:FindFirstChildOfClass("UICorner") then
				make("UICorner", { CornerRadius = UDim.new(0, 12) }, node)
			end
			make("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.fromHex(env.theme.outline),
				Thickness = 3,
			}, node)
		elseif node:IsA("TextLabel") then
			node.BackgroundTransparency = 1
			Ui.ink(env, node, "body")
		end
		if row and node.Parent == root and (node:IsA("TextLabel") or node:IsA("TextButton")) then
			local text = node :: any
			text.AutomaticSize, text.TextScaled = Enum.AutomaticSize.None, false
			text.Size, text.TextSize = UDim2.new(1, 0, 0, row), env.theme.text.body
		end
	end
	if root:IsA("Frame") then
		root.BackgroundColor3 = Color3.fromHex(Theme.shade(hue, 0.22))
		root.BackgroundTransparency, root.BorderSizePixel = 0.05, 0
		make("UIStroke", { Color = Color3.fromHex(hue), Thickness = 3 }, root)
		make("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}, root)
	end
	one(root)
	for _, node in root:GetDescendants() do
		one(node)
	end
	root.DescendantAdded:Connect(one)
end

-- Menu panels are Ui cards at Slots.panel, start closed and open one at a time (#722);
-- `section` keeps a refreshed group of rows apart inside one. #852 C dresses each card as
-- a hanging paper sail — decoration only, so the card and its text never tilt or shift.
local paperLook = ReplicatedStorage.Simulator:FindFirstChild("KiteTiers") ~= nil
-- One table, two lists (one top-level local — the chunk is near Luau's 200, see #1157):
-- cards = sailDress sways per dressed card; pets = CritterCell breath, refilled per refresh.
local windSways =
	{ cards = {} :: { (number, number) -> () }, pets = {} :: { (number, number) -> () } }
-- One loop swings every sail cord on the wind — pull streaks (GustCombo) stir the HUD and
-- reduced motion stills it live. Cords only: a card's text never moves (#852 C, post-#962).
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local windClock = 0
		game:GetService("RunService").Heartbeat:Connect(function(dt)
			if not motion.enabled() or (#windSways.cards == 0 and #windSways.pets == 0) then
				return
			end
			windClock += dt
			local wind = 0.35 + (player:GetAttribute("GustCombo") or 0) / 24
			for _, sway in windSways.cards do
				sway(windClock, wind)
			end
			for _, sway in windSways.pets do
				sway(windClock, wind)
			end
		end)
	end
end
local function stack(frame: Instance)
	make("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, frame)
end
local function list(title: string, hue: string): (Frame, ScrollingFrame)
	local card, body, close, face
	if kiteModule then -- the #1134 torn-paper panel; the menu button still toggles it
		card, body, close, face = PaperPanel.new({
			rbx = env.rbx,
			theme = require(ReplicatedStorage.Simulator.Theme),
			close = Rules.HUD_TEXT.close,
			phone = Device.read().smallScreen,
		}, { title = title, image = (Config :: any).assets and (Config :: any).assets.paperPanel })
	else
		card, body, close = Ui.panel(env, { title = title })
	end
	card.Visible, card.ZIndex = false, 10 -- an open card sits above the goal and combo
	card.BackgroundColor3 = Color3.fromHex(hue) -- the menu's own bright colour, never shaded
	if face then -- PaperPanel's face carries the tint (image or flat paper)
		face.ImageColor3, face.BackgroundColor3 = card.BackgroundColor3, card.BackgroundColor3
	end
	local dark = card:FindFirstChildOfClass("UIGradient") -- Ui.panel's dark overlay hides the tint
	if dark and dark.Name ~= "Fibre" then -- PaperPanel's fibre gradient is part of the look
		dark:Destroy()
	end
	local tear = card:FindFirstChild("Tear") -- the sail's hem notches take the menu tint too
	if tear then
		for _, notch in tear:GetChildren() do
			notch.BackgroundColor3 = card.BackgroundColor3
		end
	end
	Fit.apply(card, Slots.panel) -- 0.92 of the safe area; the list scrolls on a short phone
	local cap = require(script.ui.Layers).PANEL.max
	make("UISizeConstraint", { MaxSize = Vector2.new(cap, cap) }, card)
	local header = if kiteModule
		then nil
		else body.Parent and body.Parent:FindFirstChildOfClass("Frame")
	if header and header ~= body then
		header.BackgroundColor3 = Color3.fromHex(hue)
		local g = header:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = ColorSequence.new(Color3.fromHex(Theme.lift(hue, 0.25)), Color3.fromHex(hue))
		end
	end
	if not face then -- PaperPanel's close is already token-styled; paint's shadow probe would recolor Body
		paint(close, HUE.rebirth)
	end
	close.Activated:Connect(function()
		card.Visible = false
	end)
	local frame = make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color3.new(1, 1, 1),
	}, body)
	make("UIPadding", {
		-- The panel's own header sits above the body: rows start with a small inset.
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 16), -- room for the scroll bar, so rows sit centred
	}, frame)
	stack(frame)
	if paperLook and not face then -- PaperPanel's art carries its own torn edge and strokes
		table.insert(windSways.cards, PaperUi.sailDress(env, card, title, Theme.shade(hue, 0.25)))
	end
	card.Parent = layers.get("Panels") -- over the HUD (#1133)
	return card, frame
end
-- A shop card: what it is, what it does, and a buy button that says when you can't afford it.
local function itemRow(parent: Instance, order: number, hue: string, onBuy: () -> ()): any
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 84),
		BackgroundColor3 = Color3.fromHex(Theme.shade(hue, 0.15)),
		LayoutOrder = order,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
	make("UIStroke", { Color = Color3.fromHex(Theme.lift(hue, 0.3)), Thickness = 2 }, row)
	local name = make("TextLabel", {
		Size = UDim2.new(0.6, -16, 0.5, -8),
		Position = UDim2.fromOffset(16, 10), -- device-check: ignore (inside a slot-placed card)
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
	}, row)
	make("UITextSizeConstraint", { MaxTextSize = 30 }, name)
	local what = make("TextLabel", {
		Size = UDim2.new(0.6, -16, 0.32, 0),
		Position = UDim2.new(0, 16, 0.56, 0), -- device-check: ignore (inside a slot-placed card)
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
		TextTransparency = 0.1,
	}, row)
	make("UITextSizeConstraint", { MaxTextSize = 20 }, what)
	local holder = make("Frame", {
		Size = UDim2.new(0.36, -12, 1, -20),
		Position = UDim2.new(0.64, 0, 0, 10), -- device-check: ignore (inside a slot-placed card)
		BackgroundTransparency = 1,
	}, row)
	local buy
	buy = button("", holder, function()
		if buy.Text:sub(1, 5) == "Need " or buy:GetAttribute("ShopState") == "locked" then
			sfx.play("needMore")
			return
		end
		onBuy()
	end, hue)
	buy.Parent.Size = UDim2.fromScale(1, 1)
	return { row = row, name = name, what = what, buy = buy, hue = hue }
end
-- Price on the button, or how much more is needed (greyed) when the balance is short.
local function price(item: any, cost: number, have: number, verb: string?)
	if item.card then -- a #1176 Shop card: its ribbon shows the price and the state
		item.card({ cost = cost, have = have })
	elseif have >= cost then
		item.buy.Text = `{verb or ""}{Rules.abbreviate(cost)}`
		paint(item.buy, item.hue)
	else
		item.buy.Text = string.format(Rules.HUD_TEXT.need, Rules.abbreviate(cost - have))
		paint(item.buy, HUE.locked)
	end
end
local function section(parent: Instance, order: number): Frame
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
	}, parent)
	stack(frame)
	return frame
end
-- A row with a picture: a coloured disc with an icon, a line of text, and an optional bar.
local function infoRow(
	parent: Instance,
	order: number,
	icon: string,
	text: string,
	hue: string,
	fill: number?
)
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, if fill then 76 else 64),
		BackgroundColor3 = Color3.fromHex(Theme.shade(hue, 0.1)),
		LayoutOrder = order,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, row)
	make("UIStroke", { Color = Color3.fromHex(Theme.lift(hue, 0.3)), Thickness = 2 }, row)
	local disc = make("TextLabel", {
		Size = UDim2.fromScale(0.66, 0.66), -- a square two thirds of the row's height
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
		BackgroundColor3 = Color3.fromHex(Theme.lift(hue, 0.45)),
		Text = icon,
		TextScaled = true,
	}, row)
	disc.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, disc)
	make("UIStroke", { Color = Color3.fromHex(env.theme.outline), Thickness = 2 }, disc)
	local label = make("TextLabel", {
		Size = UDim2.new(1, -84, 0, if fill then 30 else 44),
		Position = UDim2.fromOffset(70, if fill then 8 else 10), -- device-check: ignore (inside a slot-placed card)
		Text = text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	make("UITextSizeConstraint", { MaxTextSize = 24 }, label)
	if fill then
		local track = make("Frame", {
			Size = UDim2.new(1, -86, 0, 18),
			Position = UDim2.fromOffset(70, 46), -- device-check: ignore (inside a slot-placed card)
			BackgroundColor3 = Color3.fromHex(Theme.shade(hue, 0.45)),
		}, row)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
		local bar = make("Frame", {
			Size = UDim2.fromScale(math.clamp(fill, 0.04, 1), 1),
			BackgroundColor3 = Color3.fromHex(Theme.lift(hue, 0.2)),
			BorderSizePixel = 0,
		}, track)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	end
	return row
end
local function heading(parent: Instance, order: number, text: string)
	local h = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 30),
		Text = text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
	}, parent)
	make("UITextSizeConstraint", { MaxTextSize = 24 }, h)
	return h
end
-- A square collection tile: a big picture letter on the rarity colour, the name, a tag.
local function tile(
	parent: Instance,
	order: number,
	name: string,
	tag: string,
	hex: string,
	lit: boolean,
	onTap: (() -> ())?
)
	local b = make("TextButton", {
		Text = "",
		BackgroundColor3 = Color3.fromHex(hex),
		AutoButtonColor = onTap ~= nil,
		LayoutOrder = order,
	}, parent)
	b.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, b)
	make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = if lit then Color3.fromHex(env.theme.accent) else Color3.fromHex(env.theme.outline),
		Thickness = if lit then 5 else 3,
	}, b)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 205)),
	}, b)
	local glyph = make("TextLabel", {
		Size = UDim2.new(1, 0, 0.5, 0),
		Position = UDim2.fromScale(0, 0.05), -- device-check: ignore (inside a slot-placed card)
		Text = if name == StatusScreens.TEXT.hidden then "?" else name:sub(1, 1),
		TextScaled = true,
	}, b)
	make("UITextSizeConstraint", { MaxTextSize = 56 }, glyph)
	local title = make("TextLabel", {
		Size = UDim2.new(1, -8, 0.22, 0),
		Position = UDim2.new(0, 4, 0.56, 0), -- device-check: ignore (inside a slot-placed card)
		Text = name,
		TextScaled = true,
	}, b)
	make("UITextSizeConstraint", { MaxTextSize = 18 }, title)
	local small = make("TextLabel", {
		Size = UDim2.new(1, -8, 0.16, 0),
		Position = UDim2.new(0, 4, 0.79, 0), -- device-check: ignore (inside a slot-placed card)
		Text = tag,
		TextScaled = true,
	}, b)
	make("UITextSizeConstraint", { MaxTextSize = 14 }, small)
	if onTap then
		b.Activated:Connect(onTap)
	end
	return b
end
local function grid(frame: Instance)
	local old = frame:FindFirstChildOfClass("UIListLayout")
	if old then
		old:Destroy()
	end
	make("UIGridLayout", {
		CellSize = UDim2.new(0.3, 0, 0, 120), -- three tiles a row
		CellPadding = UDim2.fromOffset(10, 10),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, frame)
end
local shopCard, shop = list(Rules.MENU_TEXT.shop, HUE.shop)
do -- the tabbed Shop (#1176): paper tabs over the list, each row a cut-paper card
	local on = function(inst, name, fn)
		local signal = if name == "Activated"
			then inst.Activated
			else inst:GetPropertyChangedSignal(name)
		signal:Connect(fn)
	end
	local opts = {
		list = shop,
		rules = require(ReplicatedStorage.Simulator.ShopTabs),
		tokens = require(ReplicatedStorage.Simulator.Theme),
		art = require(ReplicatedStorage.Simulator.ShopArt),
		tear = require(ReplicatedStorage.Framework.PaperCraft).tear,
		abbreviate = Rules.abbreviate,
		Font = Font,
		phone = Device.read().smallScreen,
		delay = task.delay,
		now = os.clock,
		on = on,
		shop = nil :: any,
	}
	env.shop = require(script.ui.ShopPanel).mount(env, opts)
	opts.shop = env.shop
	env.shopCards = require(script.ui.ShopCard).new(env, opts)
end
local petsCard, petsPanel = list(Rules.MENU_TEXT.index, HUE.pets)
local roots: { [string]: any } = { shop = shopCard, pets = petsCard } -- one open at a time

-- Perks: the game's passes (kept forever) and products, bought with Robux through Roblox's own
-- prompt; the server grants them (Monetization).
local perksCard, perksList = list("Perks", HUE.perks)
roots.perks = perksCard
-- The Robux store page (#1184): a hero banner, then Forever Perks / Boosts / Packs shelves of
-- paper cards (client/ui/StorePage), with its prompts and pass-ownership checks (StoreMount).
local perkRows = require(script.ui.StoreMount).mount(perksList, motion, Device.read().smallScreen)
local order = perkRows.count

-- The Codes panel (#1211): the paper code ticket and the group card on their own card, opened
-- from Settings; the server's RedeemCode and ClaimGroupReward decide (ui/CodesMount).
do
	local card, body = list(Rules.MENU_TEXT.codes, HUE.perks)
	roots.codes = card
	require(script.ui.CodesMount).mount(env, { card = card, list = body })
end
do -- the Minigames card (#1562): every minigame, opened from the top bar's Play
	local card, body = list(Rules.MENU_TEXT.play, HUE.goals)
	roots.play = card
	require(script.ui.MinigamesPanel).mount(env, { card = card, list = body })
end
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
	end
end
button("Perks", Slots.perksButton, function()
	Panels.toggle(roots, "perks")
end, HUE.perks)

-- Balances top-left: one coloured pill per currency, from leaderstats.
local bar = make("Frame", { BackgroundTransparency = 1 }, gui, Slots.bar)
-- Two pills a row under the level bar, as wide as it (sizePills sets the cells).
make("UIGridLayout", {
	CellPadding = UDim2.fromOffset(6, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)
local pills = {}
local pillFrames = {}
local staticPill: any = nil -- the event currency's pill (#981): visible only while it runs
-- A place event's currency (#1017: Spice) is spent only in its own place, whose HUD shows it;
-- the hub's bar leaves it out so the balances it does show keep 14 pt text on a phone.
local placeCurrency = {}
for _, event in (Config :: any).events or {} do
	placeCurrency[event.currency] = event.place ~= nil
end
for i, currency in Config.currencies do
	if placeCurrency[currency] then
		continue
	end
	-- The #1135 counter: icon + outlined number, no pill behind it.
	local counter = Counter.new({
		rbx = env.rbx,
		motion = motion,
		theme = require(ReplicatedStorage.Simulator.Theme),
		abbreviate = Rules.abbreviate,
		phone = Device.read().smallScreen,
		icon = function(name: string) -- the #1194 paper-cut medallion, on the Simulator tokens
			local tokens = require(ReplicatedStorage.Simulator.Theme)
			local art = require(ReplicatedStorage.Simulator.Icons).currency(name)
			return require(script.ui.IconArt).new(
				{ rbx = env.rbx, motion = motion, theme = tokens },
				art
			)
		end,
	}, { currency = currency })
	local pill = counter.frame
	pill.Size, pill.LayoutOrder, pill.Parent = UDim2.new(0.5, -4, 1, 0), i, bar
	pills[currency] = counter
	pillFrames[currency] = pill
	if Config.event and currency == Config.event.currency then
		staticPill = pill
	end
end
-- Pills split the bar evenly among the visible currencies — the event pill only counts
-- while its event runs (#888: a fourth currency used to overflow the bar's right edge).
local function sizePills()
	local n = 0
	for _ in pillFrames do
		n += 1
	end
	if n == 0 then
		return
	end
	-- A column per currency, hidden ones too: the shown counters pack left at one width, so a
	-- resting event currency leaves no gap between them (Persia, 12-27).
	local cols = n -- one row, as wide as the level bar
	local rows = math.ceil(n / cols)
	local pillGrid = bar:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	pillGrid.CellSize = UDim2.new(1 / cols, -math.ceil(6 * (cols - 1) / cols), 1 / rows, -4) -- device-check: ignore (Scale by the pill count)
end
sizePills()
local function have(currency: string): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency) :: any
	return if value then value.Value else 0
end
-- Quiet idle motion (#1144): engine-repeated tweens, paused while hidden, still when gated.
env.idle = require(script.ui.IdleMotion).new({
	rbx = env.rbx, -- carries Instance, UDim2, Vector2, Color3 and the NumberSequence pair
	theme = require(ReplicatedStorage.Simulator.Theme),
	motion = motion,
	loops = require(script.ui.Motion).IDLE,
	tweens = game:GetService("TweenService"),
	delay = task.delay,
})
-- Rewards fly into their counter (#1138): it holds its number until the coins land.
env.coinFly = require(script.ui.CoinFly).new({
	fx = env.fx,
	motion = motion,
	delay = task.delay,
	rules = require(ReplicatedStorage.Simulator.CoinBurst),
	from = function()
		return env.fx.centre(layers.get("FX"))
	end,
	disc = function(currency: string)
		local Tokens = require(ReplicatedStorage.Simulator.Theme)
		return Tokens.base[require(ReplicatedStorage.Simulator.Icons).currency(currency).chit]
	end,
}, { counters = pills, have = have })
local refreshPrices: () -> () = function() end
local function refreshBar()
	for currency, counter in pills do
		if not env.coinFly.held(currency) then
			counter.set(have(currency))
		end
	end
	refreshPrices()
end
-- Perk tree (#1179): the Perks card opens on its upgrade tree and tooltip, above the passes.
require(script.ui.PerkPanel).mount(env, { config = Config, list = perksList, have = have })
-- Big train button in the thumb zone; everything else waits in the menus.
local trainButton = button("Train", Slots.train, function()
	if not Config.train.gust then -- Gust Riding pulls instead (below)
		remotes.Train:FireServer()
		env.tapWind.tap() -- the swoosh and the kite's tug (#1137); the gain pops below
		if env.comboMeter then -- a capped combo's timer restarts (#1203)
			env.comboMeter.tapped()
		end
	end
	if (player:GetAttribute("RushAura") or 0) > workspace:GetServerTimeNow() then
		sfx.play("rushTap") -- the rush winner's goofy tap (#846)
	end
end, HUE.train, true) -- silent: players tap Train nonstop
env.idle.shine(trainButton) -- Train is the one primary call to action
-- Every tap feels like wind (#1137): pop at the tap, counter pulse, kite tug; client-only.
env.tapWind = require(script.ui.TapWind).mount(env, {
	button = trainButton,
	counter = pillFrames[Config.train.currency],
	currency = Config.train.currency,
	sfx = sfx,
	camera = env.camera, -- rapid-tap juice (#888): pitch up + wobble on a streak
})
-- Charge ring, power tiers, press sink, Breeze burst and the Auto tag (#1204).
require(script.ui.TrainCharge).mount(env, {
	button = trainButton,
	counter = pillFrames[Config.train.currency],
	config = Config,
})
-- Roblox's touch jump button in paper (#1199): the PlayerModule keeps its place and its jumps.
require(script.ui.JumpSkin).mount({
	rbx = env.rbx,
	motion = motion,
	theme = require(ReplicatedStorage.Simulator.Theme),
	icons = require(ReplicatedStorage.Simulator.Icons),
	iconArt = require(script.ui.IconArt),
	pad = require(ReplicatedStorage.Simulator.ThumbPad),
	root = player:WaitForChild("PlayerGui"),
	spawn = task.spawn,
	wait = task.wait,
})
-- Gust Riding (#852, spec train.gust): Train is hold-to-pull the kite string. A press sends
-- PullStart and a release PullRelease; the server judges the timing on its own clock. While a
-- gust is in its Perfect window the button says so (Gust.cue, display only). Touch holds the
-- button; E and ButtonL2 hold the pull on keyboard and pad.
if Config.train.gust then
	local start, release = remotes:WaitForChild("PullStart"), remotes:WaitForChild("PullRelease")
	local pulling = false
	local function pull(down: boolean)
		if down ~= pulling then
			pulling = down
			if down then
				(start :: RemoteEvent):FireServer()
			else
				(release :: RemoteEvent):FireServer()
				if env.comboMeter then -- a pull is a hands-on Train tap too (#1203)
					env.comboMeter.tapped()
				end
			end
		end
	end
	trainButton.MouseButton1Down:Connect(function()
		pull(true)
	end)
	trainButton.MouseButton1Up:Connect(function()
		pull(false)
	end)
	trainButton.MouseLeave:Connect(function() -- a thumb sliding off lets go
		pull(false)
	end)
	Actions.bind(ContextActionService, "GustPull", {
		title = Rules.PULL_TEXT.hold,
		keyboard = { Enum.KeyCode.E },
		gamepad = { Enum.KeyCode.ButtonL2 },
		menu = true, -- the Train button is the touch target
	}, function(state)
		pull(state == Enum.UserInputState.Begin)
	end)
	task.spawn(function()
		while true do
			local seed = workspace:GetAttribute("GustSeed")
			if seed then
				local cue = Gust.cue(workspace:GetServerTimeNow(), seed)
				trainButton.Text = if cue.perfect
					then Rules.PULL_TEXT.release
					else Rules.PULL_TEXT.hold
			end
			task.wait(0.05)
		end
	end)
	-- Gust ribbons (#852 lane B): each gust is a streak of wind sweeping across the sky above the
	-- player, right overhead as it passes (Gust.ribbon), so the Perfect moment shows on the sky.
	-- Drawn locally each frame, never sent; it drops out while the frame rate is low-end.
	local ribbon = Instance.new("Part")
	ribbon.Name, ribbon.Anchored, ribbon.CanCollide, ribbon.CanQuery =
		"GustRibbon", true, false, false
	ribbon.Color, ribbon.CastShadow, ribbon.Material, ribbon.Size =
		Color3.new(1, 1, 1), false, Enum.Material.Neon, Vector3.new(0.4, 0.4, 36)
	local fps = 60
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		fps = Device.smoothFps(fps, dt)
		local seed, camera = workspace:GetAttribute("GustSeed"), workspace.CurrentCamera
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local phase = if seed and not Device.read(fps).lowEnd
			then Gust.ribbon(workspace:GetServerTimeNow(), seed)
			else nil
		if phase and root and camera then
			local right = camera.CFrame.RightVector
			local at = (root :: BasePart).Position + Vector3.new(0, 16, 0) + right * phase * 60
			ribbon.CFrame = CFrame.lookAt(at, at + right)
			ribbon.Transparency = 0.15 + 0.85 * phase * phase -- fades in, brightest overhead, out
			ribbon.Parent = workspace
		else
			ribbon.Parent = nil
		end
	end)
end
-- Sky Rings (#852 lane D, spec rings): the open trail's rings, drawn locally above the train pad
-- from the shared clock, seed and anchor (SkyRings.spot, where the server judges them). Flying the
-- kite (a game's `KiteAt` attribute, else the character) through the next ring sends PassRing
-- once; the server checks it and pays the shower. The next ring glows in the accent colour.
if Config.rings then
	local spec, beads = Config.rings, 12
	local passRing = remotes:WaitForChild("PassRing") :: RemoteEvent
	local hoops, run, shown = {}, { trail = -1, next = 1 }, nil :: number?
	for i = 1, spec.count do
		local hoop = Instance.new("Model")
		hoop.Name = `SkyRing{i}`
		for _ = 1, beads do
			local bead = Instance.new("Part")
			bead.Shape, bead.Anchored, bead.CanCollide, bead.CanQuery =
				Enum.PartType.Ball, true, false, false
			bead.CastShadow, bead.Material, bead.Size = false, Enum.Material.Neon, Vector3.one * 1.2
			bead.Parent = hoop
		end
		hoops[i] = hoop
	end
	local function paintHoops(n: number)
		for i, hoop in hoops do
			hoop.Parent = if run.trail == n and i < run.next then nil else workspace
			local colour = if i == run.next
				then Color3.fromHex(palette.accent)
				else Color3.new(1, 1, 1)
			for _, bead in hoop:GetChildren() do
				local part = bead :: BasePart
				part.Color = colour
			end
		end
	end
	game:GetService("RunService").RenderStepped:Connect(function()
		local seed, at = workspace:GetAttribute("RingSeed"), workspace:GetAttribute("RingAnchor")
		local n = SkyRings.trail(spec, workspace:GetServerTimeNow())
		if not (seed and at and n) then
			for _, hoop in hoops do
				hoop.Parent = nil
			end
			shown = nil
			return
		end
		local anchor = { x = at.X, y = at.Y, z = at.Z }
		if shown ~= n then -- a new trail: place its rings once, each facing along the trail
			shown, run.trail, run.next = n, n, 1
			for i, hoop in hoops do
				local spot = SkyRings.spot(spec, anchor, n, i, seed)
				for b, bead in hoop:GetChildren() do
					local a = b / beads * 2 * math.pi
					local part, ring = bead :: BasePart, Vector3.new(0, math.cos(a), math.sin(a))
					part.Position = Vector3.new(spot.x, spot.y, spot.z) + ring * spec.radius
				end
			end
			paintHoops(n)
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local kite = player:GetAttribute("KiteAt") or (root and (root :: BasePart).Position)
		local through = kite
			and SkyRings.flyBy(spec, run, n, { x = kite.X, y = kite.Y, z = kite.Z }, anchor, seed)
		if through then
			passRing:FireServer(through)
			paintHoops(n)
		end
	end)
end
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local trainSize = trainButton:FindFirstChildOfClass("UITextSizeConstraint")
		if trainSize then
			trainSize.MaxTextSize = 44
		end
		-- Left menu column: the same menus as the top bar, big and coloured, by the thumb.
	end
end
local shopButton = button(Rules.MENU_TEXT.shop, Slots.shopButton, function()
	Panels.toggle(roots, "shop")
end, HUE.shop)
-- A red count on Shop: how many things this player can buy right now.
-- It hugs the diamond's upper-right edge (PaperUi.UNDER), not the wide slot's far corner.
local badge = make("TextLabel", {
	Size = UDim2.fromScale(0.34, 0.34), -- a third of the button's height, square
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	AnchorPoint = Vector2.new(-0.4, 0.5),
	Position = UDim2.fromScale(0.5, 0.12), -- device-check: ignore (inside a slot-placed card)
	BackgroundColor3 = Color3.fromHex(HUE.rebirth),
	Visible = false,
	ZIndex = 5,
}, shopButton)
badge.BackgroundTransparency = 0
make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
-- Journey: progress to the next zone, top centre-right, filling as Breeze comes in.
local journey = make("Frame", {
	BackgroundColor3 = Color3.fromHex(Theme.shade(HUE.zone, 0.3)),
}, gui, Slots.journey)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, journey)
make("UIStroke", { Color = Color3.fromHex(env.theme.outline), Thickness = 3 }, journey)
local setJourneyFill: (number) -> ()
local zoneRoute = kiteModule and Rules.ZONE_ROUTE -- the kite route, or one continuous bar
if zoneRoute then
	setJourneyFill = function() end -- the kite route below reads the whole state (#1205)
else
	local journeyFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromHex(HUE.zone),
		BorderSizePixel = 0,
	}, journey)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, journeyFill)
	setJourneyFill = function(progress: number)
		journeyFill.Size = UDim2.fromScale(progress, 1)
	end
end
local journeyTextH = if zoneRoute then 0.55 else 1
local journeyText = make("TextLabel", {
	Size = UDim2.new(1, 0, journeyTextH, 0),
	TextScaled = true,
	ZIndex = 3,
}, journey)
make("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 12 }, journeyText)
if not zoneRoute then -- the plain bar still opens Journey on a tap, as the route did (#1205)
	-- The bar is about 20 px tall on a landscape phone, so its tap target is centred on the bar
	-- and never under 44 x 44, as ZoneRoute's is (Devin review, #1562).
	local journeyTap = make("TextButton", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- device-check: ignore (centred on the slot-placed bar)
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 5,
	}, journey)
	make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, journeyTap)
	journeyTap.Activated:Connect(function()
		if env.openJourney then
			env.openJourney()
		end
	end)
end
-- Per-zone HUD accents (#1214): the journey bar and its bows take the zone's tokens and
-- cross-fade with the sky on a zone change.
env.zoneHud = require(script.ui.ZoneHud).mount({
	player = player,
	config = Config,
	zoneTheme = require(ReplicatedStorage.Simulator.ZoneTheme),
	theme = require(ReplicatedStorage.Simulator.Theme),
	motion = motion,
	Color3 = Color3,
})
env.zoneHud.add(journey, "BackgroundColor3", "skyDeep")
-- White in the lighter weight with a thin ink edge, like the other HUD text (Persia, 12-27).
journeyText.TextColor3 = Color3.new(1, 1, 1)
journeyText.FontFace = Font.new(journeyText.FontFace.Family, Enum.FontWeight.Medium)
local journeyEdge = journeyText:FindFirstChildOfClass("UIStroke") :: UIStroke
journeyEdge.Thickness = 1.5 -- Ui.ink's 2 px read as bold
if zoneRoute then -- the zone bar as a kite route (#1205): emblem, kite string, next zone's preview
	local Route = require(ReplicatedStorage.Simulator.ZoneRoute)
	local view = require(script.ui.ZoneRoute).new(env, {
		config = Config,
		rules = Route,
		theme = require(ReplicatedStorage.Simulator.Theme),
		zoneTheme = require(ReplicatedStorage.Simulator.ZoneTheme),
		iconArt = require(script.ui.IconArt),
		route = require(script.ui.RouteString),
		text = journeyText,
		bind = function(b, fn)
			b.Activated:Connect(fn)
		end,
		onTap = function()
			sfx.play("click")
			local tap = remotes:FindFirstChild("StackTap")
			if tap then
				(tap :: RemoteEvent):FireServer("zonebar") -- analytics only (server/StackTaps)
			end
			if env.openJourney then
				env.openJourney()
			end
		end,
	})
	view.root.Parent = journey
	table.insert(windSways.cards, view.step) -- the shared wind loop: the kite hover and ready glow
	env.zoneRoute = function(balance: number)
		local state = Route.state(Config.zones, function(id)
			return player:GetAttribute(`Zone_{id}`) == true
		end, balance, player:GetAttribute("Rebirths") or 0)
		view.set(state, Route.label(state, Rules.HUD_TEXT.allZones))
	end
end
-- Level: the kite's level in a gold disc, and a bar filling toward the next level's price.
local level = make(
	"Frame",
	{ BackgroundColor3 = Color3.fromHex("#5a2fd6") }, -- a vivid violet (Persia, 12-26)
	gui,
	Slots.level
)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, level)
make("UIStroke", { Color = Color3.fromHex(env.theme.outline), Thickness = 3 }, level)
local setLevelFill: (number) -> ()
if kiteModule then
	-- The level bar as a kite tail (#1139): a clipped shimmer fill, bows that flutter and pop
	-- as it reaches them, a LEVEL N! stamp on level-up — on the strip UNDER the text line.
	local tail = require(script.ui.LevelBar).new(
		{ rbx = env.rbx, motion = motion, fx = env.fx, delay = task.delay },
		{
			theme = require(ReplicatedStorage.Simulator.Theme),
			rules = require(ReplicatedStorage.Simulator.LevelBar),
			bow = require(script.ui.PaperBow),
			phone = Device.read().smallScreen,
		}
	)
	tail.root.Position = UDim2.new(0, 26, 0.6, 0) -- device-check: ignore (inside a slot)
	tail.root.Size = UDim2.new(1, -30, 0.34, 0)
	tail.root.Parent = level
	-- Sibling ZIndex: on the card itself the stamp draws over the level text and the disc.
	tail.stamp.Parent, tail.stamp.Position = level, UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred on the card)
	table.insert(windSways.cards, tail.step) -- the shared wind loop: bows only, never text
	setLevelFill, env.levelBar = tail.set, tail
else
	local levelFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromHex(HUE.goals),
		BorderSizePixel = 0,
	}, level)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, levelFill)
	setLevelFill = function(progress: number)
		levelFill.Size = UDim2.fromScale(progress, 1)
	end
end
-- The level disc sits inside the bar's left end, a little taller than the bar: nothing crosses
-- the safe area, so it is never cut (Persia, 12-27).
local levelDisc = make("TextLabel", {
	Size = UDim2.fromScale(1, 1.25),
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromScale(0, 0.5), -- device-check: ignore (inside a slot-placed card)
	BackgroundColor3 = Color3.fromHex(env.theme.accent),
	TextScaled = true,
	ZIndex = 4,
}, level)
levelDisc.BackgroundTransparency = 0
make("UICorner", { CornerRadius = UDim.new(1, 0) }, levelDisc)
make("UIStroke", {
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = Color3.fromHex(env.theme.outline),
	Thickness = 3,
}, levelDisc)
-- With a bow tail under the bar the label keeps the top line and the tail takes the strip.
local levelTextH = if kiteModule then 0.55 else 1
local levelText = make("TextLabel", {
	Size = UDim2.new(1, -24, levelTextH, 0),
	Position = UDim2.fromOffset(24, 0), -- device-check: ignore (inside a slot-placed card)
	TextScaled = true,
	ZIndex = 3,
}, level)
make("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 11 }, levelText)
-- Kite Road (#852): the level bar opens a scrollable card of every kite tier — its level,
-- name, perk and folded abilities, and a 3D preview from KiteMeshes (an icon when a tier has
-- none). Owned rows are lit, the next tier is highlighted, later ones dim but stay readable.
if kiteModule then
	-- A game's own shared module (games/<slug>/shared), so the template's checker sees `any`.
	local KiteTiers: any = require(kiteModule :: any)
	local kiteStore = ReplicatedStorage:FindFirstChild("KiteMeshes")
	local kiteCard, kiteList = list(KiteTiers.TEXT.title, HUE.zone)
	roots.kites = kiteCard
	local kiteBody = section(kiteList, 1)

	-- The next tier's model in a ViewportFrame, framed to fill it; the kite glyph for the other
	-- tiers and one with no mesh yet, so every row still previews.
	local function kitePreview(parent: Instance, tier: any, live: boolean): Frame
		local frame = make("Frame", {
			Size = UDim2.new(0, 72, 0.86, 0), -- 72 px in the 84 px row
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0), -- device-check: ignore (inside a slot-placed card)
			BackgroundTransparency = 1,
		}, parent)
		-- FxPool's one live ViewportFrame previews the next kite; the rest show the glyph (#1146).
		local source = tier.mesh and kiteStore and kiteStore:FindFirstChild(tier.mesh)
		local view = source and live and env.fx.lease("viewport")
		if source and view then
			view:ClearAllChildren() -- a reused lease keeps its last kite
			view.Size, view.BackgroundTransparency = UDim2.fromScale(1, 1), 1
			view.Parent = frame -- its own row (it was the codes row's Redeem holder)
			local world = make("WorldModel", {}, view)
			source:Clone().Parent = world
			local pivot, size = source:GetBoundingBox()
			local away = math.max(size.X, size.Y, size.Z)
			local cam = Instance.new("Camera")
			cam.CFrame =
				CFrame.lookAt(pivot.Position + Vector3.new(away, away * 0.6, away), pivot.Position)
			cam.Parent = view
			view.CurrentCamera = cam
		else
			local icon = make("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				Text = KiteTiers.TEXT.icon,
				TextScaled = true,
			}, frame)
			make("UITextSizeConstraint", { MaxTextSize = 44 }, icon)
		end
		return frame
	end

	local renderKites: () -> () = function() end
	local function kiteRow(at: number, tier: any, index: number, state: string)
		local hue = if state == "next"
			then HUE.goals
			elseif state == "owned" then HUE.zone
			else HUE.locked
		local row = make("Frame", {
			Size = UDim2.new(1, 0, 0, 84),
			BackgroundColor3 = Color3.fromHex(Theme.shade(hue, 0.15)),
			LayoutOrder = at,
		}, kiteBody)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, row)
		make("UIStroke", {
			Color = Color3.fromHex(
				if state == "next" then env.theme.accent else Theme.lift(hue, 0.3)
			),
			Thickness = if state == "next" then 4 else 2,
		}, row)
		if state == "later" then
			row.BackgroundTransparency = 0.55
		end
		local preview = kitePreview(row, tier, state == "next")
		if state == "later" then
			preview.BackgroundTransparency = 0.4
		end
		local levelLine = make("TextLabel", {
			Size = UDim2.new(1, -96, 0, 26),
			Position = UDim2.new(0, 92, 0, 10), -- device-check: ignore (inside a slot-placed card)
			Text = string.format(KiteTiers.TEXT.level, tier.at) .. "  " .. tier.name,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		}, row)
		make("UITextSizeConstraint", { MaxTextSize = 22 }, levelLine)
		local what = make("TextLabel", {
			Size = UDim2.new(1, -96, 0, 34),
			Position = UDim2.new(0, 92, 0, 40), -- device-check: ignore (inside a slot-placed card)
			Text = `{tier.perk} — {KiteTiers.abilityText(index)}`,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
		}, row)
		make("UITextSizeConstraint", { MaxTextSize = 16 }, what)
		if state == "later" then
			levelLine.TextTransparency, what.TextTransparency = 0.45, 0.45
		end
		if state == "next" then
			local tag = make("TextLabel", {
				Size = UDim2.new(0, 48, 0.26, 0), -- 22 px in the 84 px row
				Position = UDim2.new(1, -56, 0, 8), -- device-check: ignore (inside a slot-placed card)
				BackgroundColor3 = Color3.fromHex(env.theme.accent),
				Text = KiteTiers.TEXT.next,
				TextScaled = true,
			}, row)
			tag.BackgroundTransparency = 0
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, tag)
			make("UITextSizeConstraint", { MaxTextSize = 14 }, tag)
		end
	end

	renderKites = function()
		for _, node in kiteBody:GetDescendants() do -- the live preview goes back to FxPool
			if node:IsA("ViewportFrame") then
				env.fx.release(node)
			end
		end
		for _, child in kiteBody:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local kiteLevel = player:GetAttribute("Upgrade") or 0
		local nextIndex = #KiteTiers.TIERS + 1
		for i, tier in KiteTiers.TIERS do
			if kiteLevel < tier.at then
				nextIndex = i
				break
			end
		end
		for i, tier in KiteTiers.TIERS do
			local state = if i < nextIndex
				then "owned"
				elseif i == nextIndex then "next"
				else "later"
			kiteRow(i, tier, i, state)
		end
	end
	player:GetAttributeChangedSignal("Upgrade"):Connect(function()
		if kiteCard.Visible then -- a shut card holds no viewport (#1191); opening re-renders
			renderKites()
		end
	end)
	kiteCard:GetPropertyChangedSignal("Visible"):Connect(function()
		if kiteCard.Visible then
			return
		end
		for _, node in kiteBody:GetDescendants() do
			if node:IsA("ViewportFrame") then
				env.fx.release(node) -- FxPool's one viewport goes to whoever opens next
			end
		end
	end)

	-- The level bar itself is the opener: an invisible tap target over the disc and fill.
	local levelTap = make("TextButton", {
		Text = "", -- the stock "Button" text showed through the level bar
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, level)
	levelTap.Activated:Connect(function()
		sfx.play("click")
		if levelText:GetAttribute("Ready") then -- "Level up!" buys it, as the Shop card does
			env.levelUp.asked()
			remotes.Upgrade:FireServer()
			return
		end
		renderKites()
		Panels.toggle(roots, "kites")
	end)
	-- Kite Locker (#1191), opened from the Kite Road card: every kite flying on a sky stage,
	-- with Equip. The server owns every kite: Equip fires EquipEventKite, which checks.
	local tokens = require(ReplicatedStorage.Simulator.Theme)
	local lockerText = require(ReplicatedStorage.Simulator.KiteLocker).TEXT
	local lockerCard, lockerList = list(lockerText.title, HUE.zone)
	roots.locker = lockerCard
	local locker = require(script.ui.KiteLockerPanel).mount({
		theme = tokens,
		motion = motion,
		fx = env.fx,
	}, {
		card = lockerCard,
		body = lockerList,
		config = Config,
		tiers = KiteTiers.TIERS,
		phone = Device.read().smallScreen,
		abilities = KiteTiers.abilityText,
		preview = function(entry: any) -- PlayerKites sets the builder once its kites load
			return if KiteTiers.preview then KiteTiers.preview(entry) else nil
		end,
		equip = function(id: string?)
			local equip = remotes:FindFirstChild("EquipEventKite") :: RemoteEvent?
			if equip then
				equip:FireServer(id)
			end
		end,
		step = function(fn: (number) -> ())
			local c = game:GetService("RunService").PreRender:Connect(fn)
			return function()
				c:Disconnect()
			end
		end,
		iconArt = require(script.ui.IconArt),
		icons = require(ReplicatedStorage.Simulator.Icons),
		art = { rbx = env.rbx, motion = motion, theme = tokens },
	})
	local function refreshLocker()
		local owned = string.split(player:GetAttribute("EventKites") or "", ",")
		local upgrades = player:GetAttribute("Upgrade") or 0 -- `level` is the HUD's level bar
		locker.refresh(upgrades, owned, player:GetAttribute("EventKite"))
	end
	for _, name in { "Upgrade", "EventKites", "EventKite" } do
		player:GetAttributeChangedSignal(name):Connect(refreshLocker)
	end
	refreshLocker()
	button(lockerText.open, section(kiteList, 0), function()
		local opened = remotes:FindFirstChild("KiteLockerOpen") :: RemoteEvent?
		if opened and not lockerCard.Visible then
			opened:FireServer() -- a funnel step; the server only counts it
		end
		kiteCard.Visible = false -- Kite Road hands FxPool's viewport back before the stage asks
		Panels.toggle(roots, "locker")
	end, HUE.zone)
end
env.critters = button("Critters", Slots.petsButton, function()
	Panels.toggle(roots, "pets")
end, HUE.pets)
local shopActions = section(shop, 1)
local session = Rules.session() -- this session's confirmed gains, for the summary panel
-- Momentum (#1203): the server's Train combo as a paper chit beside Train that heats, punches,
-- shakes every 5th level and at the cap (a Feedback wow), drains a timer ring and tips away.
if Rules.COMBO.hud then -- off in Kite Rush: Auto already says it (Persia, 12-27)
	env.comboMeter = require(script.ui.ComboMeter).new(
		{ rbx = env.rbx, motion = motion, fx = env.fx, tweens = env.tweens, delay = task.delay },
		{
			theme = require(ReplicatedStorage.Simulator.Theme),
			rules = require(ReplicatedStorage.Simulator.ComboMeter),
			max = Rules.COMBO.max,
			window = Rules.COMBO.window,
			phone = Device.read().smallScreen,
			ping = function()
				return player:GetNetworkPing()
			end,
			milestone = function(kind: "reward" | "wow", target: GuiObject)
				Feedback.play(
					gui,
					"Combo",
					kind,
					{ target = target, settings = settings, quiet = true }
				)
			end,
		}
	)
	Fit.apply(env.comboMeter.root, (Slots :: any).combo) -- no slot while `hud` is off
	env.comboMeter.root.Parent = gui
	player:GetAttributeChangedSignal("Combo"):Connect(function()
		env.comboMeter.set(player:GetAttribute("Combo"))
	end)
	-- Game feel (#295): every server-confirmed gain answers with Feedback. Breeze in is the
	-- Train payoff (number pop, bar bounce), a new rebirth is a wow.
end
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	for _, value in stats:GetChildren() do
		local last = value.Value
		value.Changed:Connect(function(now)
			if now < last then
				sfx.play("buy") -- a balance only drops when something is bought
				env.shopCards.spent(pillFrames[value.Name]) -- coins fly into the card bought
			end
			if value.Name == Config.train.currency and now > last then
				session.earned += now - last
				env.tapWind.gain(now - last) -- the "+N" pop: merged, at the tap (#1137)
				Feedback.play(
					gui,
					"Train",
					"reward",
					-- quiet: Breeze comes in every tap (and every second with Auto Train)
					{ target = trainButton, settings = settings, quiet = true }
				)
			elseif now > last then
				env.coinFly.gain(value.Name, now - last) -- a reward's coins (#1138)
			end
			last = now
			refreshBar()
		end)
	end
	refreshBar()
end)
env.rebirthFold = require(script.ui.RebirthMount).mount(env) -- the #1145 fold and stamp
local rebirths = player:GetAttribute("Rebirths")
player:GetAttributeChangedSignal("Rebirths"):Connect(function()
	local now = player:GetAttribute("Rebirths")
	env.rebirthFold.climb(rebirths, now)
	if rebirths ~= nil and now > rebirths then
		session.rebirths += 1
		Feedback.play(gui, "Rebirth", "wow", { target = bar, settings = settings, quiet = true })
		sfx.play("rebirth")
	end
	rebirths = now
end)
-- Per-zone eggs (#793): the egg of the zone in view, else the nearest open one below it.
local zoneIndex = 1
local refreshEgg: () -> () = function() end
local function currentEgg(): any
	return Rules.eggFor(Config, Config.zones[zoneIndex].id, function(zoneId)
		return player:GetAttribute(`Zone_{zoneId}`) == true
	end)
end
-- Shop cards, cheapest first: the training upgrade, the egg, the zones, then rebirth.
local currency = Config.train.currency
local upgradeItem = itemRow(shopActions, 1, HUE.shop, function()
	env.levelUp.asked() -- only the player's own buy celebrates (#1185), never a save load
	remotes.Upgrade:FireServer()
end)
local upgrade = upgradeItem.buy
local eggItem = itemRow(shopActions, 2, HUE.egg, function()
	remotes.HatchEgg:FireServer(currentEgg().id, player:GetAttribute("FastHatch") == true)
end)
local egg = eggItem.buy
eggItem.name.Text = Config.egg.name
eggItem.what.Text = Rules.HUD_TEXT.hatch
for kind, item in { upgrade = upgradeItem, egg = eggItem } do
	env.shopCards.dress(item, kind)
	env.shop.add(item.row, kind)
end
local zoneItems = {}
for i, zone in Config.zones do
	if zone.cost > 0 then
		local item = itemRow(shopActions, 2 + i, HUE.zone, function()
			zoneIndex = i -- the shop's egg follows the zone you go to
			remotes.UnlockZone:FireServer(zone.id)
			remotes.EnterZone:FireServer(zone.id)
			refreshEgg()
		end)
		item.name.Text = zone.name
		-- Big multipliers read short (#975): x45, x1.6K, x1.6M.
		item.what.Text = string.format(Rules.HUD_TEXT.perTap, Rules.times(1 + zone.bonus), currency)
		zoneItems[zone.id] = { item = item, zone = zone }
		env.shopCards.dress(item, "zone")
		env.shop.add(item.row, "zone", 2 + i)
	end
end
-- The hub's zone gates (#1193): each gate's paper card and prompt as it streams in, and its
-- unlock burst (client/ui/GateMount). The server checks every unlock and flight.
do -- scoped: frees top-level local registers (Luau allows 200)
	local gates = require(script.ui.GateMount).mount(env, {
		rules = require(ReplicatedStorage.Simulator.ZoneGates),
		hues = require(ReplicatedStorage.Simulator.ZoneTheme),
		theme = require(ReplicatedStorage.Simulator.Theme),
		config = Config,
		player = player,
		remotes = remotes,
		gui = player:WaitForChild("PlayerGui"),
		collection = game:GetService("CollectionService"),
		phone = Device.read().smallScreen,
		abbreviate = Rules.abbreviate,
		have = have,
		now = os.clock,
	})
	player:GetAttributeChangedSignal("Rebirths"):Connect(gates.refresh)
	for _, zone in Config.zones do
		player:GetAttributeChangedSignal(`Zone_{zone.id}`):Connect(gates.refresh)
	end
	task.spawn(function() -- the gate's "Need N more" follows the balance
		local stats = player:WaitForChild("leaderstats")
		stats:WaitForChild(Config.train.currency).Changed:Connect(gates.refresh)
		gates.refresh()
	end)
end
-- #1181: a zone map flight, or a respawn at the hub, moves the shop's egg with you.
player:GetAttributeChangedSignal("Zone"):Connect(function()
	local here = player:GetAttribute("Zone") or Config.zones[1].id
	for i, zone in Config.zones do
		zoneIndex = if zone.id == here then i else zoneIndex
	end
	refreshEgg()
end)
-- Pass rows (2026-12-26): Zone Warp lists every unlocked zone to warp to; Auto Hatch toggles
-- the server hatching the shown egg. Owners only; the server checks the pass and the zone.
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local function passName(key: string): string
			for _, pass in Config.monetization.passes do
				if pass.perk[key] then
					return pass.name
				end
			end
			return key
		end
		local passRows = section(shopActions, 19)
		local autoItem = itemRow(passRows, 0, HUE.egg, function()
			local on = player:GetAttribute("AutoHatching") ~= true
			remotes.AutoHatch:FireServer(on, if on then currentEgg().id else nil)
		end)
		autoItem.name.Text = passName("autoHatch")
		env.shopCards.dress(autoItem, "pass")
		env.shop.add(passRows, "pass")
		local warpItems = {}
		for i, zone in Config.zones do
			local item = itemRow(passRows, i, HUE.zone, function()
				zoneIndex = i
				remotes.Warp:FireServer(zone.id)
				refreshEgg()
			end)
			item.name.Text, item.what.Text = passName("warp"), zone.name
			item.buy.Text = Rules.PERK_TEXT.warpGo
			warpItems[zone.id] = item
			env.shopCards.dress(item, "warp")
		end
		local function refreshPassRows()
			local fast = player:GetAttribute("FastHatch") == true -- Fast Hatch hatches three a tap
			eggItem.what.Text = if fast then Rules.PERK_TEXT.hatch3 else Rules.HUD_TEXT.hatch
			local auto = player:GetAttribute("AutoHatching") == true
			autoItem.row.Visible = player:GetAttribute("AutoHatch") == true
			autoItem.what.Text, autoItem.buy.Text =
				currentEgg().name, if auto then Rules.PERK_TEXT.on else Rules.PERK_TEXT.off
			for id, item in warpItems do
				item.row.Visible = player:GetAttribute("ZoneWarp") == true
					and player:GetAttribute(`Zone_{id}`) == true
			end
		end
		for _, attr in { "FastHatch", "AutoHatch", "AutoHatching", "ZoneWarp" } do
			player:GetAttributeChangedSignal(attr):Connect(refreshPassRows)
		end
		for _, zone in Config.zones do
			player:GetAttributeChangedSignal(`Zone_{zone.id}`):Connect(refreshPassRows)
		end
		refreshPassRows()
		-- Event kites (#981): a small Shop section while the event runs, a row per spec kite: Buy for
		-- event currency, then Equip, or Flying (tap to land it). After the event only owned kites'
		-- rows stay, to switch or land them; owned kites of other events (#1017) get rows too, so a
		-- dune kite can be flown here. Rows key on `id`; the server checks.
	end
end
local eventKites, eventSpec: any = section(shopActions, 20), Config -- kites are optional
local eventKiteItems = {}
for i, kite in EventKites.all(Config) do
	local item = itemRow(eventKites, i, HUE.egg, function()
		local owned = string.split(player:GetAttribute("EventKites") or "", ",")
		local flying = player:GetAttribute("EventKite") == kite.id
		if not table.find(owned, kite.id) then
			remotes.BuyEventKite:FireServer(kite.id)
		else
			remotes.EquipEventKite:FireServer(if flying then nil else kite.id)
		end
	end)
	item.name.Text = string.format(Rules.TEMPEST_TEXT.kite, kite.name, kite.bonus)
	item.what.Text, item.what.TextWrapped = kite.perk, true
	-- taller rows: the spec's perk line wraps to two lines at 14 on a 390 px phone
	item.row.Size = UDim2.new(1, 0, 0, 110)
	for _, label in { item.name, item.what } do
		label:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize = 14
	end
	eventKiteItems[kite.id] = { item = item, kite = kite }
	env.shopCards.dress(item, "kite") -- keeps the two-line perk: a taller card
end
env.shop.add(eventKites, "kite")
shopActions.Visible = false -- every row and section now lives on a tab's page
local function refreshEventKites()
	local on = Rules.event(Config, math.floor(workspace:GetServerTimeNow()), game.PlaceId)
	local owned = string.split(player:GetAttribute("EventKites") or "", ",")
	local shown = EventKites.shown(Config, owned, on)
	eventKites.Visible = next(shown) ~= nil
	for id, row in eventKiteItems do
		row.item.row.Visible = shown[id] == true
		if table.find(owned, id) then
			local flying = player:GetAttribute("EventKite") == id
			row.item.card(
				{ cost = 0, have = 0, owned = true },
				if flying then Rules.TEMPEST_TEXT.flying else Rules.TEMPEST_TEXT.equip
			)
		else
			price(row.item, row.kite.cost, have(eventSpec.event.currency))
		end
	end
end
player:GetAttributeChangedSignal("EventKites"):Connect(refreshEventKites)
player:GetAttributeChangedSignal("EventKite"):Connect(refreshEventKites)
-- Rebirth (prestige) has its own card: what you have, what the next one gives, what resets.
local rebirthCard, rebirthList = list("Rebirth", HUE.rebirth)
roots.rebirth = rebirthCard
local rebirthInfo = section(rebirthList, 1)
env.rebirthGlow = require(script.ui.ActionGlow).attach(
	{ -- the stack's Rebirth tile (#1206)
		rbx = env.rbx,
		motion = motion,
		theme = require(ReplicatedStorage.Simulator.Theme),
		delay = task.delay,
		beat = require(script.ui.Motion).PRESET.rise.time,
	},
	env.stack("rebirth", Rules.HUD_TEXT.rebirth, function()
		Panels.toggle(roots, "rebirth")
	end)
)
local function refreshRebirth(balance: number)
	for _, child in rebirthInfo:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local n = player:GetAttribute("Rebirths") or 0
	local cost = math.floor(Config.rebirth.baseCost * Config.rebirth.growth ^ n)
	env.rebirthGlow.set(require(ReplicatedStorage.Simulator.ActionStack).rebirth(cost, balance))
	local now, after = Rules.rebirthMultiplier(Config, n), Rules.rebirthMultiplier(Config, n + 1)
	infoRow(rebirthInfo, 1, "★", `{n} rebirths: x{Rules.times(now)} {currency}`, HUE.rebirth)
	infoRow(rebirthInfo, 2, "🚀", `Next: x{Rules.times(after)} {currency}`, HUE.goals)
	infoRow(
		rebirthInfo,
		3,
		"💨",
		`{Rules.abbreviate(math.min(balance, cost))} / {Rules.abbreviate(cost)} {Config.rebirth.currency}`,
		HUE.zone,
		balance / cost
	)
	infoRow(
		rebirthInfo,
		4,
		"↺",
		`Resets {table.concat(Config.rebirth.reset, ", ")}. Keeps critters and zones.`,
		HUE.locked
	)
	-- The milestone ladder (#976): every spec rung ticked off, the next one lit with a
	-- progress bar; once the listed rungs are climbed the generated titles take over.
	local rowOrder, nextRung = 4, RebirthPerks.next(Config, n)
	local title = player:GetAttribute("RebirthTitle")
	if title and title ~= "" then
		rowOrder += 1
		infoRow(rebirthInfo, rowOrder, "★", title, HUE.goals)
	end
	for _, rung in (Config.rebirth.perks :: any) or {} do
		rowOrder += 1
		local isNext = nextRung ~= nil and rung.at == nextRung.at
		infoRow(
			rebirthInfo,
			order,
			if rung.at <= n then "✓" elseif isNext then "→" else "·",
			`{rung.at}: {Rules.perkLine(rung)}`,
			if rung.at <= n then HUE.rebirth elseif isNext then HUE.goals else HUE.locked,
			if isNext then math.clamp(n / rung.at, 0, 1) else nil
		)
	end
	if nextRung and nextRung.perk == "title" then
		rowOrder += 1
		infoRow(
			rebirthInfo,
			order,
			"→",
			`{nextRung.at}: {Rules.perkLine(nextRung)}`,
			HUE.goals,
			math.clamp(n / nextRung.at, 0, 1)
		)
	end
end
local rebirthItem = itemRow(rebirthList, 10, HUE.rebirth, function()
	env.rebirthFold.asked() -- only the player's own rebirth folds the screen (#1145)
	remotes.Rebirth:FireServer()
end)
rebirthItem.name.Text = Rules.HUD_TEXT.rebirth
rebirthItem.what.Text =
	`Start over: x{1 + Config.rebirth.bonusPerRebirth} {currency}, again each rebirth`
do -- the #1185 level-up celebration on the FX layer, reached as env.levelUp (no main-chunk local)
	local LevelUp = require(ReplicatedStorage.Simulator.LevelUp)
	local card = require(script.ui.LevelUp).new({
		rbx = env.rbx,
		motion = motion,
		fx = env.fx,
		delay = task.delay,
		connect = function(skipTarget, fn)
			skipTarget.Activated:Connect(fn)
		end,
	}, {
		theme = require(ReplicatedStorage.Simulator.Theme),
		rules = LevelUp,
		phone = Device.read().smallScreen,
	})
	card.root.Parent = layers.get("FX")
	Fit.apply(card.root, Slots.levelUp)
	local tiers = kiteModule and (require(kiteModule :: any) :: any).TIERS
	local askedAt, base = nil :: number?, 0
	local function bindSkip(skip: () -> ())
		Actions.bind(ContextActionService, "LevelUpSkip", {
			title = LevelUp.TEXT.skip,
			keyboard = { Enum.KeyCode.Return },
			gamepad = { Enum.KeyCode.ButtonB },
			menu = true, -- the card itself is the touch target
		}, function(state)
			if state == Enum.UserInputState.Begin then
				skip()
			end
		end)
		return function()
			Actions.unbind(ContextActionService, "LevelUpSkip")
		end
	end
	env.levelUp = {
		asked = function()
			askedAt = os.clock()
		end,
		climb = function(from: number, to: number)
			if not LevelUp.shouldPlay(from, to, askedAt, os.clock()) then
				return
			end
			base = if card.root.Visible then math.min(base, from) else from -- a burst of buys merges
			local plan = LevelUp.plan({
				from = base,
				to = to,
				bonus = Config.upgrade.bonus,
				every = Rules.UPGRADE_MILESTONE,
				currency = currency,
				tiers = tiers,
			})
			if plan then
				card.play(plan, bindSkip)
				if env.levelBar then -- the bar's own flash and stamp, on the same guarded climb
					env.levelBar.levelled(plan.level)
				end
			end
		end,
	}
end
local seenLevel = player:GetAttribute("Upgrade") or 0
local function refreshUpgrade()
	local now = player:GetAttribute("Upgrade") or 0
	env.levelUp.climb(seenLevel, now)
	if now > seenLevel then
		local kind = if Rules.isMilestone(now) then "wow" else "reward"
		Feedback.play(gui, "Upgrade", kind, { target = upgrade, settings = settings, quiet = true })
		sfx.play("levelUp")
	end
	seenLevel = now
	upgradeItem.name.Text = string.format(Rules.HUD_TEXT.upgradeLevel, Config.upgrade.name, now + 1)
	upgradeItem.what.Text =
		string.format(Rules.HUD_TEXT.upgradeWhat, math.floor(Config.upgrade.bonus * 100), currency)
	refreshPrices()
end
refreshPrices = function()
	local balance = have(currency)
	local affordable = 0
	local nextZone
	for _, zone in Config.zones do
		if zone.cost > 0 and player:GetAttribute(`Zone_{zone.id}`) ~= true then
			nextZone = nextZone or zone
			if balance >= zone.cost then
				affordable += 1
			end
		end
	end
	if env.zoneRoute then
		env.zoneRoute(balance)
	elseif nextZone then
		setJourneyFill(math.clamp(balance / nextZone.cost, 0.03, 1))
		-- short enough for a phone (Slots.journey declares 17 characters)
		local pct = math.floor(math.min(balance / nextZone.cost, 1) * 100)
		journeyText.Text = `{nextZone.name} {pct}%`
	else
		setJourneyFill(1)
		journeyText.Text = Rules.HUD_TEXT.allZones
	end
	if balance >= Rules.upgradeCost(Config, player:GetAttribute("Upgrade") or 0) then
		affordable += 1
	end
	local nextEgg = currentEgg()
	if have(nextEgg.currency or Config.egg.currency) >= nextEgg.cost then
		affordable += 1
	end
	badge.Visible, badge.Text = affordable > 0, tostring(affordable)
	local lv = player:GetAttribute("Upgrade") or 0
	local stars = player:GetAttribute("Rebirths") or 0
	local nextCost = Rules.upgradeCost(Config, lv)
	levelDisc.Text = tostring(lv + 1)
	setLevelFill(math.clamp(balance / nextCost, 0.04, 1))
	levelText:SetAttribute("Ready", balance >= nextCost) -- the bar's tap buys while it is
	levelText.Text = if balance >= nextCost -- 12 characters at most (Slots.level)
		then "Level up!"
		else `Lv {lv + 1}{if stars > 0 then ` ★{stars}` else ""} {math.floor(
			math.min(balance / nextCost, 1) * 100
		)}%`
	price(upgradeItem, Rules.upgradeCost(Config, player:GetAttribute("Upgrade") or 0), balance)
	local shownEgg = currentEgg()
	local eggCost = player:GetAttribute(`EggCost_{shownEgg.id}`) or shownEgg.cost -- first-hatch price
	price(eggItem, eggCost, have(shownEgg.currency or Config.egg.currency))
	for _, z in zoneItems do -- owned says Go; a zone the server wants rebirths for is locked
		z.item.card({
			cost = z.zone.cost,
			have = balance,
			owned = player:GetAttribute(`Zone_{z.zone.id}`) == true,
			needs = (z.zone :: any).rebirths,
			rebirths = player:GetAttribute("Rebirths") or 0,
		}, Rules.HUD_TEXT.go)
	end
	local reborn = player:GetAttribute("Rebirths") or 0
	local cost = Config.rebirth.baseCost * Config.rebirth.growth ^ reborn
	price(rebirthItem, math.floor(cost), have(Config.rebirth.currency))
	refreshRebirth(have(Config.rebirth.currency))
	refreshEventKites()
end
player:GetAttributeChangedSignal("Upgrade"):Connect(refreshUpgrade)
-- Zone unlocked: a pop-up that bounces in, names the zone and its bonus, then fades.
local unlock = make("Frame", {
	BackgroundColor3 = Color3.fromHex(HUE.zone),
	Visible = false,
	ZIndex = 20,
}, gui, Slots.unlock)
unlock.BackgroundTransparency = 0
make("UISizeConstraint", { MaxSize = Vector2.new(520, 140) }, unlock)
make("UICorner", { CornerRadius = UDim.new(0, 20) }, unlock)
make("UIStroke", { Color = Color3.fromHex(env.theme.outline), Thickness = 4 }, unlock)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromHex(Theme.lift(HUE.zone, 0.35)), Color3.fromHex(HUE.zone)),
}, unlock)
local unlockScale = make("UIScale", { Scale = 0 }, unlock)
local unlockTop = make("TextLabel", {
	Size = UDim2.fromScale(1, 0.38),
	Text = Rules.HUD_TEXT.zoneUnlocked,
	TextScaled = true,
	ZIndex = 21,
}, unlock)
local unlockName = make("TextLabel", {
	Size = UDim2.fromScale(1, 0.55),
	Position = UDim2.fromScale(0, 0.4), -- device-check: ignore (inside a slot-placed card)
	TextScaled = true,
	ZIndex = 21,
}, unlock)
unlockTop.TextColor3 = Color3.fromHex(env.theme.accent)
local unlockSeq = 0
local function showUnlock(zone: any)
	unlockSeq += 1
	local seq = unlockSeq
	unlockName.Text =
		string.format(Rules.HUD_TEXT.zoneName, zone.name, Rules.times(1 + (zone.bonus or 0)))
	unlock.Visible, unlockScale.Scale = true, 0
	env.tweens
		:Create(
			unlockScale,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		:Play()
	task.delay(2.8, function()
		if seq ~= unlockSeq then
			return
		end
		local out = env.tweens:Create(unlockScale, TweenInfo.new(0.25), { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		if seq == unlockSeq then
			unlock.Visible = false
		end
	end)
end
-- Zones already open when the player joins load in silently; only new unlocks pop.
local opened: { [string]: boolean } = {}
for _, zone in Config.zones do
	opened[zone.id] = player:GetAttribute(`Zone_{zone.id}`) == true
end
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local loaded = false
		task.delay(5, function()
			loaded = true
		end)
		player.AttributeChanged:Connect(function(name)
			if name:sub(1, 5) == "Zone_" or name == "Rebirths" or name:sub(1, 8) == "EggCost_" then
				refreshPrices()
			end
			if name:sub(1, 5) == "Zone_" and player:GetAttribute(name) == true then
				local id = name:sub(6)
				if loaded and not opened[id] then
					local zone = Rules.zone(Config, id)
					if zone then
						showUnlock(zone)
						sfx.play("zoneUnlock")
					end
				end
				opened[id] = true
			end
		end)
	end
end
refreshUpgrade()
-- Funny fail (#295 game feel): the server says an egg tapped too early wobbled and bonked.
remotes:WaitForChild("EggFumble").OnClientEvent:Connect(function()
	Feedback.play(gui, "EggFumble", "fail", { target = egg, settings = settings, quiet = true })
end)

-- Index panel: tap a pet to equip or unequip it; during a trade, to offer it or take it back.
local petsHeading = heading(petsPanel, 0, "Your critters - tap to equip")
-- #1141: one live preview (the epic's single-viewport budget) above the floating grid.
local petPreview = section(petsPanel, 1)
local pets = section(petsPanel, 3) -- under the tools strip (#1209, mounted below)
grid(pets)
local items, trade, seenSync = {}, nil, false
local trading = section(petsPanel, 4)
local theirs = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 44),
	TextScaled = true,
	Visible = false,
}, trading)
local confirm = button("Confirm", trading, function()
	remotes.TradeConfirm:FireServer()
end, HUE.shop)
local idle = confirm.BackgroundColor3
local cancel = button("Cancel", trading, function()
	remotes.TradeCancel:FireServer()
end, HUE.rebirth)
local function refreshPets()
	for _, child in pets:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- The real equip total (base + rebirth perks + Pet Slots pass), from the server (#989).
	local worn, total = 0, player:GetAttribute("EquipSlots") or Config.inventory.slots
	for _, item in items do
		worn += if item.equipped then 1 else 0
	end
	petsHeading.Text = string.format(Rules.HUD_TEXT.equipped, worn, total)
	-- #1141: floating CritterCells — dupes counted per critter id, breath via windSways.pets.
	-- Function-local require: keeps CritterCell off the chunk's 200-register budget (#1157).
	local CritterCell = require(script.ui.CritterCell)
	local cellEnv = {
		rbx = env.rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		phone = Device.read().smallScreen,
		countText = Rules.HUD_TEXT.copies,
		cue = env.rarityCue,
	}
	local copies: { [string]: number } = {}
	for _, item in items do
		copies[item.id] = (copies[item.id] or 0) + 1
	end
	table.clear(windSways.pets)
	-- The tools strip's sort and filters order the grid (#1209); a function-local require.
	local shelfOrder = require(script.ui.CritterShelfBar).order(items)
	require(script.ui.CritterShelfBar).refresh(items)
	require(script.ui.CritterPick).refresh(items)
	-- The tapped critter spins on a slow turntable; the selected uid rides on a frame
	-- attribute so it survives re-syncs without spending a chunk local. First equipped
	-- (else first owned) is the default pick; cells keep the static thumbnail (a ViewportFrame
	-- per cell would blow the single-viewport budget).
	local petStore = ReplicatedStorage:FindFirstChild("PetMeshes")
	local orbitSway: ((number, number) -> ())?
	local previewView: any = nil -- the leased ViewportFrame (env.fx returns it to the pool)
	local function renderPreview()
		if orbitSway then -- the old viewport is gone: stop driving its camera
			local i = table.find(windSways.pets, orbitSway)
			if i then
				table.remove(windSways.pets, i)
			end
			orbitSway = nil
		end
		if previewView then
			env.fx.release(previewView)
			previewView = nil
		end
		for _, child in petPreview:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local uid = pets:GetAttribute("SelectedUid") :: any
		if not (uid and items[uid]) then
			uid = nil
			for k, it in items do
				if it.equipped then
					uid = k
					break
				end
			end
			uid = uid or next(items)
		end
		local item = uid and items[uid]
		if not item then
			return
		end
		local name = Rules.petName(Config, item.id)
		local pet = Rules.pet(Config, item.id)
		local hex = if pet
			then RewardFx.rarityColour(Config.collection.rarities, pet.rarity)
			else HUE.pets
		local source = petStore and petStore:FindFirstChild(item.id)
		local view = source and env.fx.lease("viewport") or nil -- budget: one live viewport
		if view then
			for _, c in view:GetChildren() do -- pooled: drop the last model and camera
				c:Destroy()
			end
			view.Size = UDim2.new(0.4, 0, 0, 110)
			view.BackgroundTransparency = 1
			view.Parent = petPreview
			previewView = view
			local world = make("WorldModel", {}, view)
			source:Clone().Parent = world
			local pivot, size = source:GetBoundingBox()
			local away = math.max(size.X, size.Y, size.Z)
			local cam = Instance.new("Camera")
			cam.Parent = view
			view.CurrentCamera = cam
			local orbit = function(t: number, _wind: number)
				local a = t * 0.9
				cam.CFrame = CFrame.lookAt(
					pivot.Position + Vector3.new(math.sin(a) * away, away * 0.5, math.cos(a) * away),
					pivot.Position
				)
			end
			orbitSway = orbit
			table.insert(windSways.pets, orbit)
		else
			local glyph = make("TextLabel", {
				Size = UDim2.new(1, 0, 0, 110),
				BackgroundTransparency = 1,
				TextScaled = true,
				TextColor3 = Color3.fromHex(hex),
			}, petPreview)
			glyph.Text = string.upper(name:sub(1, 1))
			make("UITextSizeConstraint", { MaxTextSize = 72 }, glyph)
		end
		make("TextLabel", {
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			TextScaled = true,
			Text = pet and (name .. " · " .. pet.rarity) or name,
		}, petPreview)
	end
	renderPreview()
	for uid, item in items do
		if not shelfOrder[uid] then
			continue -- filtered out by the tools strip
		end
		local offered = trade and table.find(trade.mine, uid)
		local name = Rules.petName(Config, item.id)
		local pet = Rules.pet(Config, item.id)
		local hex = if pet
			then RewardFx.rarityColour(Config.collection.rarities, pet.rarity)
			else HUE.pets
		local tag = if offered
			then "Offered"
			elseif item.equipped then "Equipped"
			else (pet and pet.rarity or "")
		local cell, sway = CritterCell.new(cellEnv, {
			name = name,
			tag = { hex = hex, word = tag, rarity = pet and pet.rarity },
			equipped = item.equipped,
			favourite = item.form ~= nil or item.enchant ~= nil,
			count = copies[item.id],
			onTap = function()
				if not trade and require(script.ui.CritterPick).tap(uid) then
					return -- select mode (#1209): the tap picks, it never equips
				end
				pets:SetAttribute("SelectedUid", uid)
				renderPreview()
				if not trade then
					remotes.Equip:FireServer(uid, not item.equipped)
					return
				end
				remotes.TradeOffer:FireServer(Rules.toggleOffer(trade.mine, uid))
			end,
		})
		cell.LayoutOrder = shelfOrder[uid] -- worn first, then the strip's sort
		require(script.ui.CritterPick).decorate(cell, uid, item)
		cell.Parent = pets
		table.insert(windSways.pets, sway)
	end
	theirs.Visible, confirm.Parent.Visible, cancel.Parent.Visible =
		trade ~= nil, trade ~= nil, trade ~= nil
	if trade then
		local mark = if trade.confirmed[2] then "✓ " else ""
		theirs.Text = mark
			.. (if #trade.theirs > 0 then table.concat(trade.theirs, ", ") else "…")
		confirm.BackgroundColor3 = if trade.confirmed[1] then Color3.new(0.3, 0.8, 0.4) else idle
	end
end
-- Inventory tools (#1209): ui/CritterShelfBar's Equip Best, sort and filter chips and capacity
-- bar, and ui/CritterPick's select mode with lock and a confirmed release.
do -- scoped: frees top-level local registers (Luau allows 200)
	local tools = section(petsPanel, 2)
	local function fire(name: string, ...)
		sfx.play("click")
		local event = remotes:FindFirstChild(name) :: RemoteEvent?
		if event then
			event:FireServer(...)
		end
	end
	local toolsEnv = { theme = require(ReplicatedStorage.Simulator.Theme), motion = motion }
	local chip = require(script.ui.CritterShelfBar).mount(toolsEnv, {
		parent = tools,
		config = Config,
		phone = Device.read().smallScreen,
		petOf = Rules.pet,
		colour = function(rarity: string): string
			return RewardFx.rarityColour(Config.collection.rarities, rarity)
		end,
		fire = fire,
		refresh = refreshPets,
	})
	require(script.ui.CritterPick).mount(toolsEnv, {
		parent = tools,
		phone = Device.read().smallScreen,
		chip = chip,
		fire = fire,
		refresh = refreshPets,
	})
end
-- Notices stack as paper toasts in the notice slot (#1202, client/ui/Toasts), the most urgent
-- on top: this player's hatch reveal, a Perfect Pull, spin wins,
-- offline earnings, the daily claim (#722). A tap dismisses the top one. Rush, Gust Hour and
-- the boost timers ride their own chips under the notice slot (#1188).
local shade = Color3.fromRGB(30, 34, 60)
local note: (string, string?, string?, number?) -> ()
do -- scoped: frees top-level local registers (Luau allows 200)
	local toasts = require(script.ui.Toasts).new(
		{
			rbx = {
				Instance = Instance,
				UDim2 = UDim2,
				UDim = UDim,
				Vector2 = Vector2,
				Color3 = Color3,
				Enum = Enum,
				Font = Font,
			},
			theme = require(ReplicatedStorage.Simulator.Theme),
			motion = motion,
			stack = require(ReplicatedStorage.Simulator.ToastStack),
			bind = function(b, fn)
				local c = b.Activated:Connect(fn)
				return function()
					c:Disconnect()
				end
			end,
			phone = Device.read().smallScreen,
		},
		make("Frame", { Name = "Toasts", BackgroundTransparency = 1 }, gui, Slots.notice),
		{
			"reveal",
			"perfect",
			"spin",
			"away",
			"afk",
			"gift",
			"daily",
			"race",
			"tangle",
			"catch",
			"pinata",
			"raid",
			"event", -- ambient countdowns sit last: any live notice preempts them
		}
	)
	env.toastTop = toasts.top -- the event ribbon times itself by its seconds on top (#1562)
	require(script.ui.MinigameYield).watch(player, MinigameSession.ATTR, toasts.yield) -- toasts queue in a session (#1761)
	function note(kind: string, text: string?, hex: string?, seconds: number?)
		toasts.post(kind, text, hex, seconds ~= nil)
		if text and seconds then
			task.delay(seconds, function()
				toasts.expire(kind, text) -- only if it still says this
			end)
		end
	end
end
-- The AFK Cloud banner (#888): while the server flags OnAfk, a pill under the goal line
-- counts down to the next gift and shows the banked pot, refreshing each heartbeat tick.
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local afkBanner =
			make("TextLabel", { TextScaled = true, Visible = false }, gui, Slots.afkBanner)
		afkBanner.BackgroundTransparency = 0
		afkBanner.BackgroundColor3 = shade
		afkBanner.TextColor3 = Color3.new(1, 1, 1)
		make("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 22 }, afkBanner)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, afkBanner)
		local function refreshAfk()
			local on = player:GetAttribute("OnAfk") == true
			afkBanner.Visible = on
			if on then
				local left = player:GetAttribute("AfkGift") or 0
				afkBanner.Text = string.format(
					Rules.AFK_TEXT.banner,
					Rules.abbreviate(player:GetAttribute("AfkPot") or 0),
					math.floor(left / 60),
					left % 60
				)
			end
		end
		for _, attr in { "OnAfk", "AfkGift", "AfkPot" } do
			player:GetAttributeChangedSignal(attr):Connect(refreshAfk)
		end
		refreshAfk()
	end
end
if Config.social and Config.social.friendBonus then -- the friends boost chip (#1212)
	-- Drawn as the action column's Friends tile (Persia, 12-27): the chip runs unparented and
	-- hands the tile its text; a tap on the tile is the chip's own invite.
	-- The tile is gamepad-selectable only once Roblox says invites can open (Devin, #1562).
	local friendsTile, chip
	local invitable = false
	chip = require(script.ui.FriendsChip).mount({
		env = env,
		theme = require(ReplicatedStorage.Simulator.Theme),
		icons = require(ReplicatedStorage.Simulator.Icons),
		iconArt = require(script.ui.IconArt),
		rules = require(ReplicatedStorage.Simulator.FriendParty),
		spec = Config.social.friendBonus,
		player = player,
		players = Players,
		social = game:GetService("SocialService"),
		remote = remotes:WaitForChild("InvitePrompt"),
		parent = nil,
		place = function() end,
		onView = function(text: string)
			if not friendsTile and env.stack then
				friendsTile = env.stack("friends", text, function()
					chip.invite()
				end)
				friendsTile.button.Selectable = invitable
			end
			if friendsTile then
				friendsTile.label.Text = text
			end
		end,
		onInvite = function(can: boolean)
			invitable = can
			if friendsTile then
				friendsTile.button.Selectable = can
			end
		end,
		phone = Device.read().smallScreen,
	})
end
-- This player's hatches (#1140): the paper-egg reveal (client/ui/HatchMount), after the server
-- granted them. Auto Hatch and overflow keep the toast: rarity-coloured, held longer when rarer.
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local rarities = Config.collection.rarities
		local function reveal(item: any)
			local pet = item and Rules.pet(Config, item.id)
			if not pet then
				return
			end
			local hex = RewardFx.rarityColour(rarities, pet.rarity)
			note("reveal", "?", hex)
			task.delay(
				Accessibility.tween(
					settings,
					Rules.hatchReveal( -- Fast Hatch halves the reveal
						RewardFx.revealSeconds(rarities, pet.rarity),
						player:GetAttribute("FastHatch") == true
					)
				),
				function()
					note("reveal", `{pet.rarity}: {pet.name}`, hex, 2)
				end
			)
		end
		local hatch = require(script.ui.HatchMount).mount(env, {
			sim = ReplicatedStorage.Simulator,
			rbx = { Vector3 = Vector3, CFrame = CFrame }, -- on top of env.rbx: the model camera
			text = Rules.HUD_TEXT,
			layer = layers.get("FX"),
			place = function(frame)
				Fit.apply(frame, Slots.panel)
			end,
			device = Device,
			player = player,
			remotes = remotes,
			sfx = sfx.play,
			actions = Actions,
			game = game,
			toast = function(card)
				reveal(card.item)
			end,
		})
		-- Anyone's rare pull, server-wide (server/RarePulls): the #1186 banner on the FX layer.
		local rareBanner = require(script.ui.RareBanner).new({
			rbx = {
				Instance = Instance,
				UDim2 = UDim2,
				UDim = UDim,
				Vector2 = Vector2,
				Vector3 = Vector3,
				CFrame = CFrame,
				Color3 = Color3,
				Font = Font,
				Enum = Enum,
			},
			fx = env.fx,
			theme = require(ReplicatedStorage.Simulator.Theme),
			rule = require(ReplicatedStorage.Simulator.PullBanner),
			layer = layers.get("FX"),
			place = function(slotted)
				Fit.apply(slotted, Slots.pullBanner)
			end,
			rarities = rarities,
			colour = RewardFx.rarityColour,
			models = ReplicatedStorage:FindFirstChild("PetMeshes"),
			phone = Device.read().smallScreen,
			motion = motion,
			delay = task.delay,
		})
		remotes.RewardToast.OnClientEvent:Connect(function(event)
			if hatch.banner(event) then
				rareBanner.push(event)
			end
		end)
		remotes.InventorySync.OnClientEvent:Connect(function(synced)
			-- The first sync is the saved inventory, not new pets.
			local fresh: { any } = if seenSync
				then Rules.hatchFeel(Config, items, synced or {})
				else {}
			session.hatched += #fresh
			local auto, cards = player:GetAttribute("AutoHatching") == true, {}
			if auto and #fresh > 0 then
				sfx.play("hatch") -- the reveal card plays it as the shell tears
			end
			for _, hatched in fresh do
				Feedback.play(
					gui,
					"HatchEgg",
					hatched.kind,
					{ target = egg, settings = settings, quiet = true }
				)
				local item = (synced or {})[hatched.uid]
				local pet = item and Rules.pet(Config, item.id)
				if pet then
					local rank = RewardFx.rank(rarities, pet.rarity) or 1
					local hex = RewardFx.rarityColour(rarities, pet.rarity)
					local card = { id = item.id, name = pet.name, word = pet.rarity, hex = hex }
					card.rank, card.top, card.item = rank, #rarities, item
					table.insert(cards, card)
				end
			end
			hatch.push(cards, auto)
			seenSync, items = true, synced or {}
			refreshPets()
		end)
	end
end
player:GetAttributeChangedSignal("EquipSlots"):Connect(refreshPets)
remotes.TradeSync.OnClientEvent:Connect(function(view)
	if view and not trade and not petsCard.Visible then
		Panels.toggle(roots, "pets") -- a trade opened: show what is on offer
	end
	trade = view
	refreshPets()
end)
refreshPets() -- hides the trade controls until a trade opens

-- Goal rail (#295 part 17): next egg, next zone, next rebirth, then the index; bars ease
-- toward live progress, glow past 80% and flash on completion as the next goal slides in.
local rail, slots, railShown = GoalRail.new(), {}, {}
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		-- The quest line (#1144): paper strips with each goal's count, swaying on their slot.
		local QuestLine = require(script.ui.QuestLine)
		for i = 1, math.min(GoalRail.MAX_SLOTS, Slots.goals.count or GoalRail.MAX_SLOTS) do
			local frame = make("Frame", {}, gui, Slots.goals, i)
			local set = QuestLine.dress({
				rbx = env.rbx, -- carries Instance, UDim2, UDim, Color3, Enum and Font
				theme = require(ReplicatedStorage.Simulator.Theme),
				rules = require(ReplicatedStorage.Simulator.QuestLine),
				text = Rules.GOAL_TEXT,
				abbreviate = Rules.abbreviate,
				clock = os.clock,
				flash = require(script.ui.Motion).PRESET.rise.time,
				phone = Device.read().smallScreen,
			}, frame)
			slots[i] = { frame = frame, set = set } -- applyHints (below) re-homes the frame
			env.idle.sway(frame, true) -- kept: Goal hints unparents it and puts it back
		end
		task.spawn(function()
			while true do
				local stats = player:FindFirstChild("leaderstats")
				local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
				local seen =
					{ balance = if balance then balance.Value else 0, unlocked = {}, pets = {} }
				seen.rebirths, seen.hatched = player:GetAttribute("Rebirths") or 0, 0
				seen.upgrade = player:GetAttribute("Upgrade") or 0
				for _, zone in Config.zones do
					seen.unlocked[zone.id] = player:GetAttribute(`Zone_{zone.id}`) == true
				end
				for _, item in items do
					seen.pets[item.id], seen.hatched = true, seen.hatched + 1
				end
				seen.full, seen.egg = seen.hatched >= Config.inventory.capacity, currentEgg()
				seen.eggCost = player:GetAttribute(`EggCost_{seen.egg.id}`) -- the first-hatch price too
				rail.queue = Rules.goals(Config, seen) -- the Goals board reads the whole queue
				local shown = GoalRail.step(rail, rail.queue, 0.1)
				railShown = shown
				for i, slot in slots do
					slot.set(shown[i], rail.queue[i]) -- shown[i] is queue[i] as the rail eases it
				end
				task.wait(0.1)
			end
		end)
		-- Session summary (#295 part 20): what this session earned and the gap to the next zone or
		-- rebirth, one tap away whenever the player pauses; tap again to close.
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local goalsCard, goalsList = list(Rules.SESSION.button, HUE.goals)
		roots.goals = goalsCard
		-- The Goals board (#1178): the goal queue as paper task cards, ready first, with this
		-- session's finished goals stamped; Go opens the panel to act in (the server decides).
		local Board = require(ReplicatedStorage.Simulator.GoalBoard)
		local tracked = Board.new()
		local board = require(script.ui.GoalCards).new({
			rbx = {
				Instance = Instance,
				UDim2 = UDim2,
				UDim = UDim,
				Vector2 = Vector2,
				Color3 = Color3,
				Enum = Enum,
				Font = Font,
			},
			theme = require(ReplicatedStorage.Simulator.Theme),
			motion = motion,
			phone = Device.read().smallScreen,
		}, {
			text = Rules.GOAL_TEXT,
			icons = require(ReplicatedStorage.Simulator.GoalIcons),
			bind = function(b, fn)
				local c = b.Activated:Connect(function()
					sfx.play("click")
					fn()
				end)
				return function()
					c:Disconnect()
				end
			end,
			onGo = function(kind)
				local panel = Board.OPENS[kind]
				if panel and roots[panel] then
					Panels.toggle(roots, panel)
				end
			end,
		})
		board.frame.Parent = goalsList
		-- Achievements (#1201): the toast on the FX layer and the log page under the board, both
		-- from the server's AchievementSync (its stamp map, and the ids new since the last one).
		local paintLog = (function() -- its own function: no main-chunk registers (#1157)
			local Achievements = require(ReplicatedStorage.Simulator.Achievements)
			local tokens, phone =
				require(ReplicatedStorage.Simulator.Theme), Device.read().smallScreen
			local rbx = setmetatable({
				NumberSequence = NumberSequence,
				NumberSequenceKeypoint = NumberSequenceKeypoint,
			}, { __index = env.rbx })
			local log = require(script.ui.AchievementLog).new(
				{ rbx = rbx, motion = motion, theme = tokens, phone = phone },
				{ config = Config, rules = Achievements }
			)
			log.frame.Parent = goalsList
			local card = require(script.ui.AchievementCard).new(
				{ rbx = rbx, motion = motion },
				{ theme = tokens, rules = Achievements, phone = phone }
			)
			card.root.Parent = layers.get("FX")
			Fit.apply(card.root, Slots.achievement)
			local toast = require(script.ui.AchievementToast).new({
				delay = task.delay,
				chime = function()
					sfx.play("newKite")
				end,
				blocked = function() -- the level-up card holds the screen first
					local levelUp = layers.get("FX"):FindFirstChild("LevelUp") :: GuiObject?
					return levelUp ~= nil and levelUp.Visible
				end,
			}, card, { rules = Achievements, list = Achievements.list(Config) })
			local earned: { [string]: number } = {}
			local function repaint()
				log.render(earned)
			end
			remotes:WaitForChild("AchievementSync").OnClientEvent:Connect(function(map, new)
				if type(map) ~= "table" or type(new) ~= "table" then
					return
				end
				earned = map
				toast.push(new)
				if goalsCard.Visible then
					repaint()
				end
			end)
			return repaint
		end)()
		local function paintGoals()
			local stats = player:FindFirstChild("leaderstats")
			local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
			local seen = { balance = if balance then balance.Value else 0, unlocked = {} }
			seen.rebirths = player:GetAttribute("Rebirths") or 0
			for _, zone in Config.zones do
				seen.unlocked[zone.id] = player:GetAttribute(`Zone_{zone.id}`) == true
			end
			local lines = SessionHooks.summary(
				Rules.sessionGains(Config, session),
				Rules.sessionMilestone(Config, seen),
				Rules.OFFLINE.cap
			)
			board.render(Board.cards(tracked, rail.queue or {}), lines, os.clock())
		end
		button(Rules.SESSION.button, Slots.sessionButton, function()
			paintGoals()
			paintLog()
			Panels.toggle(roots, "goals")
		end, HUE.goals)
		-- Stamps are noted while the card is shut; it repaints only while open. An egg goal is
		-- stamped when the server tags a hatch (HatchedEgg = "<egg>:<count>", new each hatch and
		-- unset on join), never when a gift critter moves its id on. It names the egg that
		-- hatched, since Auto Hatch can keep opening another zone's.
		task.spawn(function()
			local seenHatch: string? = nil
			while true do
				task.wait(0.25)
				local hatch, reported = player:GetAttribute("HatchedEgg"), {}
				if type(hatch) == "string" and hatch ~= seenHatch then
					seenHatch = hatch
					for _, eggDef in Rules.eggs(Config) do
						if eggDef.id == string.match(hatch, "^(.*):%d+$") then
							reported.egg = string.format(Rules.GOAL_TEXT.egg, eggDef.name)
						end
					end
				end
				Board.track(tracked, rail.queue or {}, reported)
				if goalsCard.Visible then
					paintGoals()
				end
			end
		end)

		-- Free daily spin (#295 come-back hooks): earned by a few minutes of play each server day, shown
		-- with its odds before the tap; the server rolls and pays, the client only asks and celebrates.
		-- Both sit in the Daily card, under the streak (the streak panel never opens by itself).
	end
end
remotes:WaitForChild("StreakSync")
local streakPanel =
	StreakPanel.mount(remotes, nil, { gui = gui, cas = ContextActionService, menu = true })
-- The Daily card's body scrolls (#1183): the wheel, then the streak calendar, between the
-- card's title and event lines (each 34 tall, see dress below), so neither is cut off on a phone.
local spinRows = section(
	make("ScrollingFrame", {
		Name = "DailyBody",
		Size = UDim2.new(1, 0, 1, -108),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		LayoutOrder = 2,
	}, streakPanel.root),
	1
)
local spinning = false
local spinButton = button("", spinRows, function()
	if not spinning then
		remotes.Spin:FireServer()
	end
end, HUE.spin)
-- The wheel (#1182): a paper-craft roulette (client/ui/SpinWheel), each wedge showing its
-- prize and odds before the tap; the needle spins out to wherever the server's pick sits.
local prizes = Rules.SPIN.prizes
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local amounts, odds = {}, DailySpin.rows(prizes)
		for i, prize in prizes do -- "1.2K" over "8%"
			amounts[i] = `{Rules.abbreviate(prize.amount)}\n{string.match(odds[i], "%S+$")}`
		end
		local paper = { -- the paper-craft wheel and its reveal card share one dependency table
			rbx = {
				Instance = Instance,
				UDim2 = UDim2,
				UDim = UDim,
				Vector2 = Vector2,
				Color3 = Color3,
				Enum = Enum,
				Font = Font,
				NumberSequence = NumberSequence,
				NumberSequenceKeypoint = NumberSequenceKeypoint,
			},
			tokens = require(ReplicatedStorage.Simulator.Theme).base,
			Theme = require(ReplicatedStorage.Simulator.Theme),
			Roulette = require(ReplicatedStorage.Simulator.Roulette),
			motion = motion,
			phone = Device.read().smallScreen,
			onStep = function(fn)
				local c = game:GetService("RunService").PreRender:Connect(fn)
				return function()
					c:Disconnect()
				end
			end,
		}
		-- The spin stage (Persia, 12-27: the wheel "looks squashed" in the Daily card): its own
		-- wide card, the wheel as tall as the card, then Spin, its timer and the streak.
		local stage = make("Frame", { Name = "SpinStage" }, layers.get("Panels"))
		Fit.apply(stage, Slots.panel)
		make("UISizeConstraint", { MaxSize = Vector2.new(760, 440) }, stage)
		dress(stage, HUE.spin)
		stage.ZIndex, stage.BackgroundTransparency, roots.spin = 10, 0, stage
		local wheelSlot = make("Frame", {
			Size = UDim2.fromScale(0.56, 1),
			BackgroundTransparency = 1,
		}, stage)
		local side = make("Frame", {
			Size = UDim2.fromScale(0.42, 1),
			Position = UDim2.fromScale(0.58, 0), -- device-check: ignore (inside the slot-placed card)
			BackgroundTransparency = 1,
		}, stage)
		make("UIListLayout", {
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}, side)
		local titleRow = make("Frame", { -- OwnArt: dress leaves the heading's own type alone
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			LayoutOrder = 0,
		}, side)
		titleRow:SetAttribute("OwnArt", true)
		local title = make("TextLabel", { -- make() inks it as body text; the heading type wins
			Text = Rules.MENU_TEXT.daily,
			Size = UDim2.fromScale(1, 1),
		}, titleRow)
		title.FontFace, title.TextSize = Font.new("rbxasset://fonts/families/FredokaOne.json"), 34
		spinButton.Parent.LayoutOrder, spinButton.Parent.Parent = 1, side
		local streakButton = button(Rules.SPIN_TEXT.streak, side, function()
			Panels.toggle(roots, "daily")
		end, HUE.spin) -- the card's hue: another hue's shadow shows under the repainted face
		streakButton.Parent.LayoutOrder = 3
		local wheel = require(script.ui.SpinWheel).mount({
			rbx = paper.rbx,
			tokens = paper.tokens,
			Theme = paper.Theme,
			Roulette = paper.Roulette,
			motion = motion,
			sfx = sfx,
			onStep = paper.onStep,
			wait = task.wait,
			spawn = task.spawn,
			clock = os.clock,
			parent = wheelSlot,
			labels = amounts,
			phone = paper.phone,
			shown = function()
				return stage.Visible
			end,
		})
		-- As tall as the card (the aspect constraint keeps it round), centred in its half.
		wheel.root.Size, wheel.root.AnchorPoint = UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5)
		wheel.root.Position = UDim2.fromScale(0.5, 0.5) -- device-check: ignore (centred in the stage)
		-- The prize reveal (#1182) over everything on the FX layer; Collect closes it.
		paper.layer, paper.Fit, paper.slot, paper.fx = layers.get("FX"), Fit, Slots.panel, env.fx
		paper.collect = Rules.SPIN_TEXT.collect
		paper.focus = function(b: GuiObject) -- a pad lands on Collect
			if Device.read().gamepad then
				game:GetService("GuiService").SelectedObject = b
			end
		end
		local reveal = require(script.ui.SpinReveal).mount(paper)
		local function spinWheel(index: number, done: () -> ())
			spinning = true
			wheel.spin(index, function()
				spinning = false
				done()
			end)
		end
		local refreshExtra: (number?) -> ()
		local spinTimer = require(script.ui.SpinTimer).mount(paper, spinButton) -- fills to the next free spin
		local function refreshSpin()
			local left = player:GetAttribute("SpinLeft")
			spinTimer(left)
			local text = Rules.SPIN_TEXT
			spinButton.Parent.Visible = left ~= nil and left >= 0
			spinButton.Text = if left == 0
				then text.ready
				else string.format(
					text.wait,
					SessionHooks.countdown(os.time() + (left or 0), os.time())
				)
			refreshExtra(left)
		end
		-- Extra Spin (#888): when every free spin is spent, the wheel card sells one more; the
		-- server grants it through the receipt's extraSpin action, and SpinLeft flips to 0.
		local extraProduct
		local products: any = Config.monetization.products or {}
		for _, item in products do
			if item.grant and item.grant.action == "extraSpin" then
				extraProduct = item
			end
		end
		local extraButton = extraProduct
			and button("", spinRows, function()
				local barred = player:GetAttribute("SpinRestricted") == true -- paid random (#1566)
				if extraProduct.id > 0 and not extraProduct.pending and not barred then
					MarketplaceService:PromptProductPurchase(player, extraProduct.id)
				end
			end, HUE.spin)
		if extraButton then
			extraButton.Parent.LayoutOrder, extraButton.Parent.Parent = 2, side
		end
		refreshExtra = function(left: number?)
			if extraButton then
				extraButton.Parent.Visible = left == nil
					and extraProduct.id > 0
					and not extraProduct.pending -- hidden until the real product id lands (#888)
					and player:GetAttribute("SpinRestricted") ~= true -- paid random (#1566)
				extraButton.Text = string.format(Rules.SPIN_TEXT.extra, extraProduct.price or 0)
			end
		end
		player:GetAttributeChangedSignal("SpinLeft"):Connect(refreshSpin)
		player:GetAttributeChangedSignal("SpinRestricted"):Connect(refreshSpin)
		refreshSpin()
		remotes
			:WaitForChild("SpinResult").OnClientEvent
			:Connect(function(name: string, amount: number)
				local index = #prizes
				for i, prize in prizes do
					if prize.name == name then
						index = i
						break
					end
				end
				spinWheel(index, function()
					local big = index >= #prizes - 1 -- the two rarest wedges
					sfx.play("wheelWin")
					reveal.show({
						title = name,
						amount = string.format(
							Rules.SPIN_TEXT.prize,
							Rules.abbreviate(amount),
							Config.train.currency
						),
						hue = paper.Roulette.colours(paper.tokens, #prizes)[index],
						big = big,
					}, function() -- Collect: the counter answers (the server paid on the spin)
						Feedback.play(gui, "Spin", if big then "wow" else "reward", {
							amount = amount,
							target = spinButton,
							settings = settings,
							quiet = true,
						})
					end)
				end)
			end)

		-- Daily Challenges and the weekly board (#849): a 🎁 button opens a card the server keeps
		-- current through QuestSync; ClaimQuest asks for a finished pick, which pays exactly once.
	end
end
do -- scoped: frees top-level local registers (Luau allows 200)
	local questSync = remotes:WaitForChild("QuestSync") :: RemoteEvent
	remotes:WaitForChild("ClaimQuest")
	local questCard, questList = list(Rules.QUEST_TEXT.title, HUE.goals)
	roots.quests = questCard
	local questSlates: any = nil
	-- The Tempest questline (#981) rides the card as a third tab while the event runs;
	-- EventQuestSync pushes the slate, ClaimEventQuest pays a finished step once. Both remotes
	-- exist only when the spec has an event — gate the lookups or the card stalls other games.
	local eventQuestSync = if Config.event
		then remotes:WaitForChild("EventQuestSync") :: RemoteEvent
		else nil
	local claimEventRemote = if Config.event
		then remotes:WaitForChild("ClaimEventQuest") :: RemoteEvent
		else nil
	local eventSlate: { any } = {}
	local function claimEventQuest(id: string)
		if claimEventRemote then
			claimEventRemote:FireServer(id)
		end
	end

	local renderQuests: () -> () = function() end
	do -- scoped: frees top-level local registers (Luau allows 200)
		-- The stack's Quests tile (#1206): its dot counts picks a tap can claim right now.
		local questTile = env.stack("quests", Rules.HUD_TEXT.quests, function()
			Panels.toggle(roots, "quests")
			renderQuests()
		end)
		local presentButton = questTile.button
		env.idle.bob(questTile.icon.frame) -- the gift floats

		-- The hub notice board (#1180, client/QuestCard): pinned paper notes with drawn reward
		-- glyphs, a refresh timer, and a stamp once the server confirms a claim.
		local card = require(script.QuestCard).mount({
			env = env,
			list = questList,
			card = questCard,
			dot = questTile.dot,
			target = presentButton,
			remotes = remotes,
			claimEvent = claimEventQuest,
			sfx = sfx,
			gui = gui,
			settings = settings,
		})
		renderQuests = function()
			card.render(questSlates, eventSlate)
		end
	end
	questSync.OnClientEvent:Connect(function(slates)
		questSlates = slates
		renderQuests()
	end)
	if eventQuestSync then
		eventQuestSync.OnClientEvent:Connect(function(rows)
			if type(rows) == "table" then
				eventSlate = rows
			end
			renderQuests()
		end)
	end

	-- Sky Journey card (#852 lane E): a plain list a player reads at a glance — what earns
	-- points, the next step with its prize, a points bar and a Claim button, then the next few
	-- steps' prizes. JourneySync pushes the save's {points, claimed}; Claim fires ClaimJourney
	-- and the answering sync repaints. No journey block in the spec skips the whole card.
	if Config.journey then
		local spec = Config.journey
		local text = Rules.JOURNEY_TEXT
		local journeySync = remotes:WaitForChild("JourneySync") :: RemoteEvent
		local claimRemote = remotes:WaitForChild("ClaimJourney") :: RemoteEvent
		local journeyCard, journeyList = list(text.title, HUE.zone)
		roots.journey = journeyCard
		heading(journeyList, 1, text.how)
		-- #852 C follow-up: under the paper look the list is a winding string of nodes with a
		-- kite Claim; otherwise the plain rows below carry the same sync → ClaimJourney loop.
		local pathSet: ((number?, boolean, number, number, string?) -> ())?
		if kiteModule then
			local path
			path, pathSet = PaperUi.journeyPath(env, {
				name = "Journey",
				size = 12,
				claimText = text.claim,
				onClaim = function()
					claimRemote:FireServer()
				end,
			})
			path.Size, path.LayoutOrder = UDim2.new(1, 0, 0, 140), 2
			path.Parent = journeyList
		end
		local claim = if kiteModule
			then nil
			else button(text.claim, section(journeyList, 3), function()
				claimRemote:FireServer()
			end, HUE.goals)
		local rows = if kiteModule then nil else section(journeyList, 4)
		local journeyState: any = { points = 0, claimed = 0 }
		local nextRow: Instance? = nil
		local journeyTile: any = nil -- the stack's Journey tile (#1206), made below
		local renderJourney = function()
			local node, reached, progress = SkyJourney.next(spec, { journey = journeyState })
			if journeyTile then -- "!" while a step's prize waits to be claimed
				journeyTile.dot(node ~= nil and reached)
			end
			if pathSet then
				local prize = if node
					then Rules.questReward(SkyJourney.reward(spec, node))
					else text.done
				pathSet(node, reached, progress, spec.nodes, prize)
				return
			end
			if nextRow then
				nextRow:Destroy()
			end
			for _, child in rows:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			if not node then
				nextRow = infoRow(journeyList, 2, "🏁", text.done, HUE.zone)
				claim.Visible = false
				return
			end
			local prize = Rules.questReward(SkyJourney.reward(spec, node))
			local need = SkyJourney.threshold(spec, node)
			local line = string.format(text.step, node, spec.nodes, prize)
				.. "  "
				.. string.format(
					text.points,
					Rules.abbreviate(math.min(journeyState.points, need)),
					Rules.abbreviate(need)
				)
			nextRow = infoRow(journeyList, 2, "🪁", line, HUE.zone, progress)
			claim.Text = if reached then text.claim else text.locked
			paint(claim, if reached then HUE.goals else HUE.locked)
			heading(rows, 1, text.upcoming)
			for k = node + 1, math.min(spec.nodes, node + 4) do
				local reward = Rules.questReward(SkyJourney.reward(spec, k))
				infoRow(rows, k, "🎁", string.format(text.later, k, reward), HUE.zone)
			end
		end
		journeySync.OnClientEvent:Connect(function(state: any)
			if type(state) == "table" then
				journeyState = state
			end
			renderJourney()
		end)
		local map: any = nil -- #1181: Journey opens the zone map (built on first open)
		env.openJourney = function() -- the stack's tile and the zone bar's tap (#1205)
			map = map
				or require(script.ui.JourneyMap).mount({
					config = Config,
					rules = Rules,
					map = require(ReplicatedStorage.Simulator.ZoneMap),
					theme = require(ReplicatedStorage.Simulator.Theme),
					env = env,
					phone = Device.read().smallScreen,
					pad = Device.read().gamepad,
					player = player,
					remotes = remotes,
					place = function(card)
						Fit.apply(card, Slots.panel)
					end,
					have = function()
						return have(Config.train.currency)
					end,
					roots = roots,
					onRewards = function()
						Panels.toggle(roots, "journey")
						renderJourney()
					end,
				})
			Panels.toggle(roots, "map")
		end
		journeyTile = env.stack("journey", Rules.HUD_TEXT.journey, env.openJourney)
		renderJourney()
	end

	-- DEV-only tuning overlay (#587): Studio or the DEV place; read-only, so nothing reaches the server.
	do -- scoped: frees top-level local registers (Luau allows 200)
		local rate = DevOverlay.rate()
		DevOverlay.mount(
			-- Config has no DEV place id until the factory emits one from spec.publish, so Studio only.
			DevOverlay.enabled(game.PlaceId, nil, game:GetService("RunService"):IsStudio()),
			ReplicatedStorage:FindFirstChild("DevVendor")
				and ReplicatedStorage.DevVendor:FindFirstChild("Iris"),
			"Dev overlay",
			function()
				local stats = player:FindFirstChild("leaderstats")
				local balance = stats and stats:FindFirstChild(Config.train.currency) :: any
				local perMinute =
					DevOverlay.sample(rate, os.clock(), if balance then balance.Value else 0)
				local boosts = Rules.eventBonuses(LiveEvents, os.time())
				local rows = {
					`{Config.train.currency}/min: {Rules.abbreviate(perMinute)}`,
					`rebirths {player:GetAttribute("Rebirths") or 0}, upgrade {player:GetAttribute(
						"Upgrade"
					) or 0}, luck x{player:GetAttribute("Luck") or 1}`,
					`event boosts: {if #boosts > 0 then table.concat(boosts, " + ") else "none"} ({Rules.gustBanner(
						Config,
						os.time()
					)})`,
				}
				for _, goal in railShown do
					table.insert(rows, `{goal.horizon}: {goal.text} {math.floor(goal.fill * 100)}%`)
				end
				return rows
			end
		)
		-- Trade asks the nearest other player; the trade opens once they tap Trade too.
	end
	button("Trade", trading, function()
		local others = {}
		for _, other in Players:GetPlayers() do
			local pivot = other ~= player and other.Character and other.Character:GetPivot()
			if pivot then
				table.insert(others, { player = other, position = pivot.Position })
			end
		end
		local mine = player.Character and player.Character:GetPivot().Position
		local best = mine and Rules.nearest(mine, others, 30)
		if best then
			remotes.TradeAsk:FireServer(best.UserId)
		end
	end)

	-- Odds UI (#93): the egg's odds with this player's luck, updated live. Restricted players
	-- (EggRestricted) can't hatch a paid egg: they buy a chosen pet directly instead.
	local odds = env.shop.add(section(shop, 2), "odds", 3) -- on Eggs, under the egg card
	-- The paper odds cards (#1208): the shown egg's, and the event egg's while the event runs.
	-- On env, not a local: this scope is at Luau's register limit (#1157).
	env.oddsShelf = require(script.ui.OddsShelf).mount({
		rbx = env.rbx,
		Theme = require(ReplicatedStorage.Simulator.Theme),
		motion = motion,
		phone = Device.read().smallScreen,
		Odds = Odds,
		OddsBoard = require(ReplicatedStorage.Simulator.OddsBoard),
		config = Config,
		colour = RewardFx.rarityColour,
		parent = odds,
	})
	local function refreshOdds()
		local shown = currentEgg()
		local pool = Rules.eggPool(Config, shown.id)
		local collection = Collectibles.new(pool)
		eggItem.name.Text = shown.name
		refreshPrices()
		for _, child in odds:GetChildren() do
			if child:IsA("GuiObject") and not env.oddsShelf.owns(child) then
				child:Destroy()
			end
		end
		-- The pity meters ride on the cards' feet: bad luck still moves toward a rarer pet.
		local rarer = Rules.pityPool(Config, shown.id).rarities[1] -- the egg's next rarity up
		local left = player:GetAttribute(`EggPity_{shown.id}`)
		local feet = { zone = rarer and left and string.format(Rules.PITY_TEXT, rarer.name, left) }
		local eventEgg = EventEgg.spec(Config)
		for _, critter in eventEgg and eventEgg.pity and eventEgg.critters or {} do
			if critter.id == eventEgg.pity.atLeast then -- the Heroic Critter Egg's rule (#981)
				feet.event =
					string.format(Rules.TEMPEST_TEXT.pity, eventEgg.pity.every, critter.name)
			end
		end
		local now = math.floor(workspace:GetServerTimeNow())
		env.oddsShelf.refresh(shown.id, player:GetAttribute("Luck") or 1, {
			restricted = player:GetAttribute("EggRestricted") == true,
			eventOn = Rules.event(Config, now, game.PlaceId),
			feet = feet,
		})
		for _, pet in pool.collectibles do
			local petPrice = RandomPolicy.directPrice(collection, pet.id, shown.cost) :: number
			button(`Buy {pet.name} {Rules.abbreviate(petPrice)}`, odds, function()
				remotes.BuyPet:FireServer(pet.id)
			end, HUE.pets)
		end
		eggItem.row.Visible = player:GetAttribute("EggRestricted") ~= true
	end
	player:GetAttributeChangedSignal("Luck"):Connect(refreshOdds)
	player:GetAttributeChangedSignal("EggRestricted"):Connect(refreshOdds)
	for _, zone in Config.zones do -- a newly bought zone may sell a new egg, with its own meter
		player:GetAttributeChangedSignal(`Zone_{zone.id}`):Connect(refreshOdds)
		player:GetAttributeChangedSignal(`EggPity_{zone.id}`):Connect(refreshOdds)
	end
	refreshEgg = refreshOdds
	refreshOdds()

	-- Leaderboards card (#1210): Top Breeze, Most Rebirths and Best Combo with Global and
	-- Friends tabs, served by the guarded LeaderboardRequest remote; opens from Settings,
	-- L or ButtonX.
	do -- scoped: frees top-level local registers (Luau allows 200)
		local settingsRows = section(access.root, 100) -- under the settings rows
		local boardText = require(ReplicatedStorage.Simulator.HubBoards).TEXT
		local boardCard, boardList = list(boardText.title, HUE.zone)
		roots.board = boardCard
		local function toggle()
			Panels.toggle(roots, "board")
		end
		require(script.ui.LeaderMount).mount(
			env,
			{ card = boardCard, list = boardList, toggle = toggle }
		)
		button(boardText.open, settingsRows, toggle, HUE.zone)

		-- The pet index under the pets (silhouettes, completion and set bonus).
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local board = section(petsPanel, 3)
		local held = {}
		do -- the Critter Index book (#1177): its own card, opened from the top of the pets panel
			local text = require(ReplicatedStorage.Simulator.CritterIndex).TEXT
			local bookCard, bookList = list(text.title, HUE.pets)
			local small = Device.read().smallScreen
			local function colour(rarity: string): string
				return RewardFx.rarityColour(Config.collection.rarities, rarity)
			end
			local detail = require(script.ui.CritterDetail).mount({
				motion = motion,
				fx = env.fx,
				theme = require(ReplicatedStorage.Simulator.Theme),
				models = ReplicatedStorage:FindFirstChild("PetMeshes"),
				step = function(fn)
					local c = game:GetService("RunService").PreRender:Connect(fn)
					return function()
						c:Disconnect()
					end
				end,
				text = text,
				phone = small,
			}, bookCard, bookList.Parent)
			local book = require(script.ui.CritterBook).mount(env, {
				card = bookCard,
				body = bookList,
				config = Config,
				phone = small,
				colour = colour,
				pick = function(entry, page)
					detail.open(entry, page, colour(entry.rarity))
				end,
			})
			roots.book = bookCard
			button(text.title, section(petsPanel, -1), function()
				Panels.toggle(roots, "book")
			end, HUE.pets)
			remotes.InventorySync.OnClientEvent:Connect(book.refresh)
		end
		local function refreshPanel()
			for _, child in board:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			-- Index milestone buffs (#888): one row per milestone above the sets, its bar filling
			-- with the player's distinct critter count.
			local indexCount = Rules.indexCount(Config, { inventory = held })
			for i, m in Rules.indexMilestones(Config, { inventory = held }) do
				infoRow(
					board,
					i,
					if m.hit then "✓" else "🎯",
					Rules.indexMilestoneLine(Config, m, indexCount),
					HUE.pets,
					math.min(1, indexCount / m.at)
				)
			end
			for n, set in StatusScreens.index(Rules.sets(Config), Rules.owned(held)) do
				infoRow(
					board,
					n * 10,
					"★",
					`{set.name} set {set.count}  ·  {set.bonus}`,
					HUE.pets,
					set.percent / 100
				)
				local tiles = make("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = n * 10 + 1,
				}, board)
				grid(tiles)
				for i, entry in set.entries do
					local hex = if entry.silhouette
						then HUE.locked
						else RewardFx.rarityColour(Config.collection.rarities, entry.rarity)
					tile(tiles, i, entry.text, entry.rarity, hex, false)
				end
			end
		end
		remotes.InventorySync.OnClientEvent:Connect(function(synced)
			held = synced or {}
			refreshPanel()
		end)
		refreshPanel()

		-- Enchant altar (#888): the panel opens from the altar's "EnchantAltar" prompt (the world
		-- part places it). Top tiles pick the enchant, critter tiles below apply it through
		-- EnchantCritter — one enchant per critter, a second replaces it; paid in Wind Shards.
		if Config.enchant then
			local Enchant = require(ReplicatedStorage.Simulator.Enchant)
			local enchantRemote = remotes:WaitForChild("EnchantCritter") :: RemoteEvent
			local altarCard, altarList = list(Enchant.TEXT.title, HUE.spin)
			roots.enchant = altarCard
			local enchantHue = { breeze = HUE.train, luck = HUE.goals, giant = HUE.rebirth }
			local enchantName = {}
			for _, enchant in Config.enchant.enchants do
				enchantName[enchant.id] = enchant.name
			end
			local picked = Config.enchant.enchants[1] and Config.enchant.enchants[1].id
			local pickBody = section(altarList, 1)
			grid(pickBody)
			local altarBody = section(altarList, 2)
			grid(altarBody)
			local function refreshAltar()
				for _, body in { pickBody, altarBody } do
					for _, child in body:GetChildren() do
						if child:IsA("GuiObject") then
							child:Destroy()
						end
					end
				end
				for i, enchant in Config.enchant.enchants do
					tile(
						pickBody,
						i,
						enchant.name,
						Enchant.TEXT.cost:format(enchant.cost),
						enchantHue[enchant.id] or HUE.spin,
						picked == enchant.id,
						function()
							picked = enchant.id
							refreshAltar()
						end
					)
				end
				local uids = {}
				for uid in held do
					table.insert(uids, uid)
				end
				table.sort(uids, function(a, b)
					local ia, ib = held[a], held[b]
					if ia.id ~= ib.id then
						return ia.id < ib.id
					end
					return a < b
				end)
				for i, uid in uids do
					local item = held[uid]
					local pet = Rules.pet(Config, item.id)
					tile(
						altarBody,
						i,
						Rules.petName(Config, item.id),
						enchantName[item.enchant] or "",
						if pet
							then RewardFx.rarityColour(Config.collection.rarities, pet.rarity)
							else HUE.locked,
						picked ~= nil,
						picked ~= nil
								and function()
									enchantRemote:FireServer({ uid = uid, enchant = picked })
								end
							or nil
					)
				end
			end
			remotes.InventorySync.OnClientEvent:Connect(refreshAltar)
			refreshAltar()
			-- #1104 ships the prompt Enabled=false (a dead prompt until a client owns it);
			-- enable ours wherever it streams in.
			local function altarPromptOn(inst)
				if inst:IsA("ProximityPrompt") and inst.Name == "EnchantAltar" then
					inst.Enabled = true
				end
			end
			for _, inst in workspace:GetDescendants() do
				altarPromptOn(inst)
			end
			workspace.DescendantAdded:Connect(altarPromptOn)
			game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
				if prompt.Name == "EnchantAltar" then
					Panels.toggle(roots, "enchant")
				end
			end)
		end

		-- Fuse machine (#888): the panel opens from the machine's "FuseMachine" prompt (the world
		-- part places it). Tiles cover each owned critter's dupes toward a fuse set; a lit tile
		-- sends `fuse.count` uids on FuseCritter, and the server turns them into a form + shards.
		if Config.fuse then
			local Fuse = require(ReplicatedStorage.Simulator.Fuse)
			local fuseRemote = remotes:WaitForChild("FuseCritter") :: RemoteEvent
			local fuseCard, fuseList = list(Fuse.TEXT.title, HUE.egg)
			roots.fuse = fuseCard
			local formOdds = {}
			for _, form in Config.fuse.forms do
				table.insert(formOdds, `{form.name} {math.floor(form.chance * 100)}%`)
			end
			infoRow(
				fuseList,
				0,
				"⚙",
				`{table.concat(formOdds, " · ")}  {Fuse.TEXT.shards:format(Config.fuse.shards)}`,
				HUE.egg
			)
			infoRow(fuseList, 1, "🥚", Fuse.TEXT.need:format(Config.fuse.count), HUE.egg)
			local fuseBody = section(fuseList, 2)
			grid(fuseBody)
			local function refreshFuse()
				for _, child in fuseBody:GetChildren() do
					if child:IsA("GuiObject") then
						child:Destroy()
					end
				end
				local sets = Fuse.fuseable(Config.fuse, { inventory = held })
				local counts = {}
				for _, item in held do
					counts[item.id] = (counts[item.id] or 0) + 1
				end
				local ids = {}
				for id in counts do
					table.insert(ids, id)
				end
				table.sort(ids, function(a, b)
					local na, nb = sets[a] or 0, sets[b] or 0
					if na ~= nb then
						return na > nb
					end
					if counts[a] ~= counts[b] then
						return counts[a] > counts[b]
					end
					return a < b
				end)
				for i, id in ids do
					local pet = Rules.pet(Config, id)
					local can = (sets[id] or 0) > 0
					tile(
						fuseBody,
						i,
						Rules.petName(Config, id),
						if can
							then `x{sets[id]} ready`
							else `{counts[id] % Config.fuse.count}/{Config.fuse.count}`,
						if pet
							then RewardFx.rarityColour(Config.collection.rarities, pet.rarity)
							else HUE.locked,
						can,
						can
								and function()
									local uids = {}
									for uid, item in held do
										if item.id == id then
											table.insert(uids, uid)
											if #uids >= Config.fuse.count then
												break
											end
										end
									end
									fuseRemote:FireServer(uids)
								end
							or nil
					)
				end
			end
			remotes.InventorySync.OnClientEvent:Connect(refreshFuse)
			refreshFuse()
			-- #1104 ships the prompt Enabled=false (a dead prompt until a client owns it);
			-- enable ours wherever it streams in.
			local function fusePromptOn(inst)
				if inst:IsA("ProximityPrompt") and inst.Name == "FuseMachine" then
					inst.Enabled = true
				end
			end
			for _, inst in workspace:GetDescendants() do
				fusePromptOn(inst)
			end
			workspace.DescendantAdded:Connect(fusePromptOn)
			game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
				if prompt.Name == "FuseMachine" then
					Panels.toggle(roots, "fuse")
				end
			end)
		end

		-- Breeze Rush (#846): the round's scores show in Roblox's player list (a Rush column the
		-- server adds), and RushSync brings a pop-up for everyone when it ends (bigger for the
		-- winner). The countdown runs on the notice line below.
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local rushWon = make("TextLabel", {
			TextScaled = true,
			TextWrapped = true,
			Visible = false,
		}, gui, Slots.toast)
		rushWon.BackgroundTransparency = 0
		rushWon.TextColor3 = Color3.new(1, 1, 1)
		make("UITextSizeConstraint", { MinTextSize = 14 }, rushWon)
		make("UICorner", { CornerRadius = UDim.new(0, 20) }, rushWon)
		make("UIStroke", { Thickness = 4 }, rushWon)

		local function refreshRush(payload: any)
			local won = payload.won
			if won then
				local event = Rules.rushEvent(Config)
				rushWon.Text = if won.name == player.Name
					then string.format(
						Rules.RUSH_TEXT.you,
						event.perk.name,
						math.ceil(event.perk.lasts / 60)
					)
					else string.format(
						Rules.RUSH_TEXT.won,
						won.name,
						Rules.abbreviate(won.total),
						Config.train.currency
					)
				rushWon.BackgroundColor3 = if won.name == player.Name
					then Color3.fromHex(env.theme.accent)
					else shade
				rushWon.Visible = true
				task.delay(4, function()
					rushWon.Visible = false
				end)
			end
		end
		remotes:WaitForChild("RushSync").OnClientEvent:Connect(refreshRush)

		-- The winner's aura (#846): while a player's RushAura attribute holds, a goofy gold crown
		-- floats over their head and it wobbles oversized. Every client sees the attribute, so the
		-- look follows rejoins and respawns; the x2 Breeze itself runs server-side on the save.
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local auraWear = {}
		local function wearAura(target: Player)
			if auraWear[target] then
				return
			end
			if (target:GetAttribute("RushAura") or 0) <= workspace:GetServerTimeNow() then
				return
			end
			auraWear[target] = true
			task.spawn(function()
				local character = target.Character or target.CharacterAdded:Wait()
				local head = character and character:WaitForChild("Head", 10)
				if not head then
					auraWear[target] = nil
					return
				end
				local gold = Color3.fromHex(env.theme.accent)
				local crown = Instance.new("BillboardGui")
				crown.Name, crown.AlwaysOnTop = "RushAura", true
				crown.Size, crown.StudsOffset = UDim2.new(2, 0, 1, 0), Vector3.new(0, 2.6, 0)
				crown.Adornee = head
				local band = Instance.new("Frame")
				band.Size, band.AnchorPoint = UDim2.new(0.8, 0, 0.3, 0), Vector2.new(0.5, 1)
				band.Position = UDim2.new(0.5, 0, 0.85, 0) -- device-check: ignore (inside a BillboardGui crown)
				band.BackgroundColor3, band.BorderSizePixel, band.Parent = gold, 0, crown
				for i = 1, 3 do
					local tip = Instance.new("Frame")
					tip.Size, tip.AnchorPoint = UDim2.new(0.2, 0, 0.42, 0), Vector2.new(0.5, 1)
					tip.Position = UDim2.new(0.14 + (i - 1) * 0.36, 0, 0.58, 0) -- device-check: ignore (inside a BillboardGui crown)
					tip.Rotation = (i - 2) * 16
					tip.BackgroundColor3, tip.BorderSizePixel = gold, 0
					local round = Instance.new("UICorner")
					round.CornerRadius, round.Parent = UDim.new(1, 0), tip
					tip.Parent = crown
				end
				crown.Parent = head
				local base, t = head.Size, 0
				while
					head.Parent
					and (target:GetAttribute("RushAura") or 0) > workspace:GetServerTimeNow()
				do
					t += 0.05
					head.Size = base * (1.5 + 0.25 * math.sin(t * 9)) -- oversized, wobbling
					task.wait(0.05)
				end
				if head.Parent then
					head.Size = base
				end
				crown:Destroy()
				auraWear[target] = nil
			end)
		end
		local function watchAura(target: Player)
			target:GetAttributeChangedSignal("RushAura"):Connect(function()
				wearAura(target)
			end)
			target.CharacterAdded:Connect(function()
				auraWear[target] = nil -- the old head's crown died with the character
				wearAura(target)
			end)
			wearAura(target) -- a rejoin lands mid-aura: the attribute is already set
		end
		Players.PlayerAdded:Connect(watchAura)
		for _, other in Players:GetPlayers() do
			watchAura(other)
		end

		-- Gust Riding's Perfect burst (#852 lane B): each Perfect Pull in a row raises the server's
		-- GustCombo (a miss drops it to 0), so every rise is a burst on Train and a short notice.
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local perfects = player:GetAttribute("GustCombo") or 0
		player:GetAttributeChangedSignal("GustCombo"):Connect(function()
			local combo = player:GetAttribute("GustCombo") or 0
			if combo > perfects then
				local burst = Gust.burst(combo)
				note("perfect", string.format(Rules.PULL_TEXT.perfect, burst.mult), HUE.train, 1.5)
				local opts =
					{ target = trainButton, settings = settings, pitch = burst.pitch, quiet = true }
				Feedback.play(gui, "Perfect", burst.kind, opts)
				-- The screen-edge wind burst: a white rim that widens as the streak climbs, then fades.
				local edge = Gust.edge(combo, not motion.enabled())
				local camera = workspace.CurrentCamera
				if edge and camera then
					local view = camera.ViewportSize
					local rim = make("Frame", {
						Name = "WindBurst",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ZIndex = 20,
					}, gui.Parent) -- the screen's edge, not the Stage box's
					local stroke = make("UIStroke", {
						Color = Color3.new(1, 1, 1),
						Thickness = edge.width * math.min(view.X, view.Y),
						Transparency = 0.2,
					}, rim)
					local fade = TweenInfo.new(edge.seconds)
					game:GetService("TweenService")
						:Create(stroke, fade, { Transparency = 1 })
						:Play()
					task.delay(edge.seconds, rim.Destroy, rim)
				end
			end
			perfects = combo
		end)
		-- Gust Catch (#888): CatchSync carries your star count; the notice pill shows the window
		-- countdown and your haul while stars rain.
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local catchState: any = nil
		if Rules.minigames(Config).gust then
			remotes:WaitForChild("CatchSync").OnClientEvent:Connect(function(state: any)
				catchState = state
			end)
		end

		-- Storm Piñata (#888): the shared click count rides the notice pill — hits left while
		-- the window is open, then the burst line while the orbs rain down.
		local pinataLeft: number? = nil
		if Rules.minigames(Config).pinata then
			remotes:WaitForChild("PinataSync").OnClientEvent:Connect(function(state: any)
				pinataLeft = state and state.left
			end)
		end

		-- The raid lane pushes {phase, left, shields, total} on RaidSync (#990); until it does the
		-- banner rides the shared clock and just skips the shields count.
		local raidState: any = nil
		local lastEventOn = false -- a window flip repaints the egg-odds panel and the Tempest tab
		local raidSync = remotes:FindFirstChild("RaidSync")
		if raidSync then
			(raidSync :: RemoteEvent).OnClientEvent:Connect(function(state)
				raidState = state
			end)
			require(script.RaidView).mount(env, raidSync :: RemoteEvent) -- the raid HUD (#1189)
		end

		-- A weekend event dresses the HUD's base surfaces from outside and rides the notice
		-- line as a ribbon with an honest countdown (#1145, client/ui/EventMount).
		local theme = require(ReplicatedStorage.Simulator.Theme)
		local event = require(script.ui.EventMount).mount({
			dress = require(script.ui.EventDress).mount({
				motion = motion,
				Color3 = Color3,
				theme = theme,
			}),
			look = require(ReplicatedStorage.Simulator.EventLook),
			config = Config,
			rules = Rules,
			theme = theme,
			Color3 = Color3,
			placeId = game.PlaceId,
			name = Rules.TEMPEST_TEXT.short,
			roots = function()
				return { gui, layers.get("Panels") }
			end,
		})
		-- Breeze Rush, Gust Hour and the 2x boosts (#1188): one paper chip each under the notice,
		-- ticking with this loop from the server's clock and its Boost* seconds left.
		local chips = require(script.ui.ChipStack).mount({
			rbx = env.rbx,
			motion = motion,
			theme = require(ReplicatedStorage.Simulator.Theme),
			phone = Device.read().smallScreen,
			art = require(ReplicatedStorage.Simulator.EventChipArt),
			iconArt = require(script.ui.IconArt),
			chipCard = require(script.ui.ChipCard),
			count = Slots.chips.count,
			place = function(chip: any, i: number)
				chip.ZIndex = 0 -- under the notice toasts, whose waiting deck may peek over the row
				Fit.apply(chip, Slots.chips, i).Parent = gui
			end,
		})
		local ribbonClock = nil :: any -- the event ribbon reads a while on top, then hides
		task.spawn(function()
			while true do
				local now = math.floor(workspace:GetServerTimeNow())
				chips.show(require(ReplicatedStorage.Simulator.EventChips).list({
					rush = { Rules.rush(Config, now) },
					gust = { Rules.gust(now) },
					boosts = {
						breeze = player:GetAttribute("BoostBreeze") or 0,
						luck = player:GetAttribute("BoostLuck") or 0,
					},
				}, Slots.chips.count))
				note(
					"catch",
					if catchState and catchState.on
						then `{Rules.CATCH_TEXT.name} {string.format(
							Rules.CATCH_TEXT.left,
							catchState.left
						)} · {string.format(Rules.CATCH_TEXT.caught, catchState.count)}`
						else nil,
					"#ffd65a"
				)
				-- Only while the round is open on the shared clock: the server pushes no update when
				-- a round closes unhit, so the last count used to stay up for good.
				local pinataOpen = Rules.pinata(Config, now)
				note(
					"pinata",
					if not pinataOpen
						then nil
						elseif pinataLeft and pinataLeft > 0 then string.format(
							Rules.PINATA_TEXT.left,
							pinataLeft
						)
						elseif pinataLeft == 0 then string.format(
							Rules.PINATA_TEXT.burst,
							Rules.PINATA_TEXT.name
						)
						else nil,
					"#a8bcf0"
				)
				-- The Tempest event (#981): the Static pill and a countdown banner only while it
				-- runs; the raid warns and counts down on the notice line, never mid-screen.
				local eventOn = Rules.event(Config, now, game.PlaceId)
				if staticPill then
					staticPill.Visible = eventOn
					sizePills() -- cheap; the columns hold whether the event pill shows or not
				end
				if eventOn ~= lastEventOn then -- the egg-odds panel and the quest tab follow the window
					lastEventOn = eventOn
					refreshOdds()
					refreshPrices() -- and the Shop's event kites
					renderQuests()
				end
				local ribbon, tab = event.tick(now)
				-- Shown again only when the event changes (Persia, 12-26); a raid on top holds its clock.
				local showRibbon, freshRibbon
				ribbonClock, showRibbon, freshRibbon = Rules.ribbonClock(
					ribbonClock,
					`{ribbon ~= nil}{eventOn}`,
					now,
					env.toastTop() == "event"
				)
				if freshRibbon then
					note("event", nil) -- a new phase lifts a dismissal of the last one (#1562)
				end
				note("event", if showRibbon then ribbon else nil, tab) -- the HUD wears the event (#1145)
				local phase, raidLeft = Rules.raid(Config, now)
				if not eventOn then
					phase = "off" -- raids only run inside the event window
				end
				perkRows.refresh(eventOn, phase == "on")
				note(
					"raid",
					if phase == "warn"
						then string.format(Rules.TEMPEST_TEXT.warn, raidLeft // 60, raidLeft % 60)
						elseif phase == "on" then string.format(
							Rules.TEMPEST_TEXT.raid,
							raidLeft // 60,
							raidLeft % 60
						) .. if raidState and raidState.shields
							then string.format(Rules.TEMPEST_TEXT.shields, raidState.shields)
							else ""
						else nil,
					"#ff7a5c"
				)
				task.wait(1)
			end
		end)

		-- Join notice for the return hooks (server-granted): offline earnings (and a banked AFK
		-- pot joins them), then live AFK Cloud notices — a gift landing, the pot paying out.
	end
end
do -- the #1187 welcome-back card: the held away pay counts up, claimed with one intent
	local WelcomeBack = require(ReplicatedStorage.Simulator.WelcomeBack)
	local Tokens = require(ReplicatedStorage.Simulator.Theme)
	local phone = Device.read().smallScreen
	local card = require(script.ui.WelcomeCard).new({
		rbx = env.rbx,
		motion = motion,
		fx = env.fx,
		delay = task.delay,
		connect = function(target, fn)
			return target.Activated:Connect(fn)
		end,
		panel = function(title: string)
			local assets = (Config :: any).assets
			return PaperPanel.new(
				{ rbx = env.rbx, theme = Tokens, close = Rules.HUD_TEXT.close, phone = phone },
				{ title = title, image = assets and assets.paperPanel }
			)
		end,
		counter = function()
			return Counter.new({
				rbx = env.rbx,
				motion = motion,
				theme = Tokens,
				abbreviate = Rules.abbreviate,
				phone = phone,
				icon = function(name: string)
					local art = require(ReplicatedStorage.Simulator.Icons).currency(name)
					return require(script.ui.IconArt).new(
						{ rbx = env.rbx, motion = motion, theme = Tokens },
						art
					)
				end,
			}, { currency = currency })
		end,
		parts = require(script.ui.WelcomeParts).new({
			rbx = env.rbx,
			theme = Tokens,
			phone = phone,
		}),
	}, { theme = Tokens, rules = WelcomeBack })
	card.root.Parent = layers.get("Panels")
	Fit.apply(card.root, Slots.welcome)
	local _, passName = WelcomeBack.doublePass(Config)
	local function bindClaim(claim: () -> ())
		Actions.bind(ContextActionService, "WelcomeClaim", {
			title = WelcomeBack.TEXT.claim,
			keyboard = { Enum.KeyCode.Return },
			gamepad = { Enum.KeyCode.ButtonA },
			menu = true, -- the claim tab itself is the touch target
		}, function(state)
			if state == Enum.UserInputState.Begin then
				claim()
			end
		end)
		return function()
			Actions.unbind(ContextActionService, "WelcomeClaim")
		end
	end
	-- Hooks "welcome" (the held pay) and "welcomePaid" (the server paid), from the one handler.
	env.welcome = function(
		kind: string,
		amount: number,
		seconds: number?,
		double: boolean?,
		streakDay: number?,
		streakReward: number?
	)
		if kind == "welcome" then
			local streak = if streakDay and streakDay > 0
				then {
					day = streakDay,
					rewardText = if streakReward and streakReward > 0
						then Rules.abbreviate(streakReward)
						else nil,
				}
				else nil
			local plan = WelcomeBack.plan(amount, seconds or 0, double == true, passName, streak)
			card.play(plan, function()
				remotes.WelcomeClaim:FireServer()
			end, bindClaim)
		else
			local pill = pills[currency]
			card.paid(pill and env.fx.centre(pill.frame))
			sfx.play("levelUp")
		end
	end
end
remotes.Hooks.OnClientEvent:Connect(function(kind: string, amount: number, ...)
	if kind == "welcome" or kind == "welcomePaid" then
		return env.welcome(kind, amount, ...)
	end
	local fmt = if kind == "afk"
		then Rules.AFK_TEXT.paid
		elseif kind == "gift" then Rules.AFK_TEXT.gift
		else Rules.HOOK_TEXT.away
	local text = string.format(fmt, Rules.abbreviate(amount), Config.train.currency)
	note(kind, text, nil, 6)
end)

-- Top-bar menus (#585, #722): the shop, the pet index, the daily streak and Codes, each counting
-- what is new (Cues dots); opening one clears its count and closes any other panel. TopbarPlus
-- (vendored, MPL-2.0) draws the icons, gamepad-selectable. Pets owned at join count as seen.
local cueState, cues, known = Cues.new(), {}, {}
-- Daily streak and live events: StreakSync in, ClaimStreak out (#335); the Daily icon opens it.
-- The Daily card (mounted with the spin above): the top-bar Daily opens it, and a waiting
-- claim is a badge, never a pop-up (#722).
Fit.apply(streakPanel.root, Slots.panel)
make("UISizeConstraint", { MaxSize = Vector2.new(480, 520) }, streakPanel.root)
streakPanel.root.Parent = layers.get("Panels")
dress(streakPanel.root, HUE.shop, 34)
streakPanel.root.ZIndex = 10
roots.daily = streakPanel.root
-- Spin opens on the wheel (#888): title, then the scrolling body (the wheel and its button,
-- then the streak calendar of #1183: the week as paper tickets, today's claiming on a tap),
-- then the event line. The panel's own claim button and day lines stay hidden.
do
	local spinOrder = { Title = 1, Event = 5 }
	local function place(child: Instance)
		local fixed = spinOrder[child.Name]
		if fixed and child:IsA("GuiObject") then
			child.LayoutOrder = fixed
		elseif
			(child.Name == "Claim" or string.match(child.Name, "^Day%d+$"))
			and child:IsA("GuiObject")
		then
			child.Visible = false
		end
	end
	local body = streakPanel.root:WaitForChild("DailyBody")
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, body)
	local spinList = streakPanel.root:FindFirstChildOfClass("UIListLayout")
	if spinList then
		spinList.SortOrder = Enum.SortOrder.LayoutOrder
	end
	for _, child in streakPanel.root:GetChildren() do
		place(child)
	end
	streakPanel.root.ChildAdded:Connect(place)
	local calendar = require(script.ui.StreakCalendar).new(env, {
		logic = require(ReplicatedStorage.Simulator.StreakCalendar),
		art = require(script.ui.TicketArt),
		theme = require(ReplicatedStorage.Simulator.Theme),
		Font = Font,
		abbreviate = Rules.abbreviate,
		phone = Device.read().smallScreen,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		shown = function()
			return streakPanel.root.Visible
		end,
		tap = function(b: GuiButton, fn: () -> ())
			b.Activated:Connect(fn)
		end,
		claim = function()
			remotes.ClaimStreak:FireServer()
		end,
		icon = function() -- the streak's payout currency, as on the HUD counters
			local streak = (Config :: any).liveops and (Config :: any).liveops.streak
			local art = require(ReplicatedStorage.Simulator.Icons).currency(
				streak and streak.currency or "Breeze"
			)
			local theme = require(ReplicatedStorage.Simulator.Theme)
			return require(script.ui.IconArt).new(
				{ rbx = env.rbx, motion = motion, theme = theme },
				art
			).frame
		end,
		delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
	})
	calendar.root.LayoutOrder, calendar.root.Parent = 2, body
	streakPanel.watch(calendar.set)
	-- Playtime gifts shelf (#1564): zero new top-level locals.
	local retLogic = require(ReplicatedStorage.Simulator.RetentionGoals)
	local theme = require(ReplicatedStorage.Simulator.Theme)
	local giftSync = remotes:FindFirstChild("GiftSync")
	local claimGift = remotes:FindFirstChild("ClaimGift")
	local shelf = require(script.ui.GiftShelf).new(env, {
		logic = retLogic,
		theme = theme,
		config = Config,
		abbreviate = Rules.abbreviate,
		phone = Device.read().smallScreen,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		tap = function(b: GuiButton, fn: () -> ())
			b.Activated:Connect(fn)
		end,
		claim = function(slot: number)
			if claimGift then
				claimGift:FireServer(slot)
			end
		end,
	})
	shelf.root.LayoutOrder, shelf.root.Parent = 3, body
	-- The shelf ticks its countdowns; the always-visible goal strip (#1597) is gone: it sat mid-
	-- screen with no close, and Spin, Quests and Gifts have their own buttons (Persia, 12-27).
	if giftSync then
		giftSync.OnClientEvent:Connect(shelf.sync)
	end
	task.spawn(function()
		while task.wait(1) do
			shelf.tick()
		end
	end)
end
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local settingsButton = gui.Parent:FindFirstChild("AccessibilityButton")
		if settingsButton then
			dress(settingsButton :: any, HUE.spin)
		end
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
	end
	do -- scoped: frees top-level local registers (Luau allows 200)
		local settingsCard = access.root
		if settingsCard then
			local card = settingsCard :: any
			card.AnchorPoint, card.Position = Vector2.new(1, 0), UDim2.new(1, -8, 0, 64) -- device-check: ignore (inside a slot-placed card)
			card.Size = UDim2.fromOffset(300, 0) -- device-check: ignore (AutomaticSize.Y below)
			card.AutomaticSize, card.ZIndex = Enum.AutomaticSize.Y, 10
			local cardHeading = card:FindFirstChild("Title")
			if cardHeading then
				cardHeading.Text = Rules.MENU_TEXT.settings -- one name for the button and its card
			end
			dress(card, HUE.spin, 46)
			local rows = settingsCard:FindFirstChildOfClass("UIListLayout")
			if rows then
				rows.SortOrder = Enum.SortOrder.LayoutOrder -- title first, then the rows
			end
			local title = settingsCard:FindFirstChild("Title")
			if title then
				(title :: any).LayoutOrder = -1
			end
			roots.settings = settingsCard
			-- A gamepad lands on the Settings card's first control when the menu opens it (#1567).
			card:GetPropertyChangedSignal("Visible"):Connect(function()
				if card.Visible and Device.read().gamepad and env.settingsPanel then
					game:GetService("GuiService").SelectedObject = env.settingsPanel.first
				end
			end)
			-- Codes: this row opens the Codes panel (#1211).
			local codesRow = make("Frame", {
				Size = UDim2.new(1, 0, 0, 48),
				BackgroundTransparency = 1,
				LayoutOrder = 0,
			}, settingsCard)
			local codesButton = button(Rules.MENU_TEXT.codes, codesRow, function()
				Panels.toggle(roots, "codes")
			end, HUE.perks);
			(codesButton.Parent :: any).Size = UDim2.fromScale(1, 1) -- device-check: ignore (inside a slot-placed card)
		end
		-- Kite Workshop card (#852 lane F): the parts and kites the server sends on WorkshopSync. Craft
		-- sends CraftKite with the best owned part per slot (Workshop.best), in Workshop.SLOTS order;
		-- each crafted kite has a Fly button (FlyKite). A Workshop button at the top of the Shop opens
		-- it, since the top bar keeps to four menus (#722).
	end
end
if Config.workshop then
	local text = Rules.WORKSHOP_TEXT
	local card, body = list(text.title, HUE.shop)
	roots.workshop = card
	button(text.title, env.shop.add(section(shop, 0), "workshop", 0), function()
		Panels.toggle(roots, "workshop")
	end, HUE.goals)
	local craftRemote = remotes:WaitForChild("CraftKite") :: RemoteEvent
	local flyRemote = remotes:WaitForChild("FlyKite") :: RemoteEvent
	local pick: { [string]: string }? = nil
	local craft = button("", section(body, 1), function()
		if pick then
			local ids = {}
			for i, slot in Workshop.SLOTS do
				ids[i] = pick[slot]
			end
			craftRemote:FireServer(table.unpack(ids))
		end
	end, HUE.goals)
	local rows = section(body, 2)
	local function render(synced: any)
		local owned = synced.parts or {}
		local bonus, missing
		pick, bonus, missing = Workshop.best(Config.workshop, owned)
		craft.Text = if pick
			then string.format(text.craft, math.round(bonus * 100))
			else string.format(text.need, missing)
		paint(craft, if pick then HUE.goals else HUE.locked)
		for _, child in rows:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		heading(rows, 1, text.kites)
		for i, kite in synced.kites or {} do
			local line = string.format(text.kite, i, math.round(kite.bonus * 100))
			infoRow(rows, 2 * i, text.icons.kite, line, HUE.shop)
			local label = if kite.flown then text.flying else text.fly
			local hue = if kite.flown then HUE.locked else HUE.zone
			local fly = button(string.format(label, i), rows, function()
				flyRemote:FireServer(i)
			end, hue)
			local wrap = fly.Parent :: Frame
			wrap.LayoutOrder = 2 * i + 1
		end
		heading(rows, 1000, text.parts)
		local parts = Workshop.owned(Config.workshop, owned)
		for i, row in parts do
			local fmt = if row.shiny then text.shiny else text.part
			local icon = if row.shiny then text.icons.shiny else text.icons.part
			local line = string.format(fmt, row.part.name, row.part.slot, row.count)
			infoRow(rows, 1000 + i, icon, line, HUE.pets)
		end
		if #parts == 0 then
			heading(rows, 1001, text.empty)
		end
	end
	local workshopSync = remotes:WaitForChild("WorkshopSync") :: RemoteEvent
	workshopSync.OnClientEvent:Connect(render)
	render({})
end
Panels.exclusive(roots, function(root, fn)
	root:GetPropertyChangedSignal("Visible"):Connect(fn)
end)
-- Upright, menu cards are bottom sheets (#1197); every card unfolds, folds and hazes (#1207).
require(script.ui.PanelFx).mount(env, roots, require(script.ui.PanelSheet).mount(env, roots))
require(script.ui.PadNav).mount(env, roots, remotes) -- gamepad ring, card groups and B (#1195)
-- Notify Me (#888): the update board's prompt RSVPs the player to the spec's Experience Event.
require(script.ui.NotifyMe).mount({
	prompts = game:GetService("ProximityPromptService"),
	social = game:GetService("SocialService"),
	eventId = function()
		return workspace:GetAttribute("NextUpdateEvent") :: string?
	end,
})
-- Overhead titles (#888): the server-stamped Rebirth/EventTitle floats as "[Title]" overhead.
require(script.ui.OverheadTitles).mount({
	rbx = { Instance = Instance, UDim2 = UDim2, Vector3 = Vector3, Color3 = Color3 },
	players = Players,
	theme = require(ReplicatedStorage.Simulator.Theme).base, -- tokens, not the module
	font = Enum.Font.FredokaOne,
})
local TopbarPlus: any = require(ReplicatedStorage.Vendor.TopbarPlus)
local topbar = Topbar.mount(
	TopbarPlus,
	{
		{
			id = "menu:shop",
			label = Rules.MENU_TEXT.shop,
			open = function()
				Panels.toggle(roots, "shop")
			end,
		},
		{
			id = "menu:index",
			label = Rules.MENU_TEXT.index,
			open = function()
				Panels.toggle(roots, "pets")
			end,
		},
		{
			id = "menu:daily",
			label = Rules.MENU_TEXT.daily,
			open = function() -- Spin opens the wheel's own stage; the calendar is a tap from it
				Panels.toggle(roots, "spin")
			end,
		},
		{ -- every minigame from the GUI (Persia, 12-27), not only scattered in the world (#1562)
			id = "menu:play",
			label = Rules.MENU_TEXT.play,
			open = function()
				Panels.toggle(roots, "play")
			end,
		},
		{ -- Codes on the top bar where players look for it (Persia, 12-27), not only in Settings
			id = "menu:codes",
			label = Rules.MENU_TEXT.codes,
			open = function()
				Panels.toggle(roots, "codes")
			end,
		},
		{
			id = "menu:settings",
			label = Rules.MENU_TEXT.settings,
			open = function()
				Panels.toggle(roots, "settings")
			end,
		},
	},
	cueState,
	function()
		return cues
	end
)
-- Shop and Index by key and pad too (the press only).
for menu, root in { shop = "shop", index = "pets" } do
	local key, pad = table.unpack(Rules.MENU_KEYS[menu])
	Actions.bind(ContextActionService, `Menu_{menu}`, {
		title = Rules.MENU_TEXT[menu],
		keyboard = { (Enum.KeyCode :: any)[key] },
		gamepad = { (Enum.KeyCode :: any)[pad] },
		menu = true,
	}, function(state)
		if state == Enum.UserInputState.Begin then
			Panels.toggle(roots, root)
		end
	end)
end
do -- scoped: frees top-level local registers (Luau allows 200)
	do -- scoped: frees top-level local registers (Luau allows 200)
		local joined = false
		remotes.InventorySync.OnClientEvent:Connect(function(synced)
			for id in Rules.owned(synced) do
				if not known[id] then
					known[id] = true
					local cue = Cues.dot(`index:{id}`, "menu:index")
					table.insert(cues, cue)
					if not joined then
						Cues.act(cueState, cue.id)
					end
				end
			end
			joined = true
			topbar.sync()
		end)
		-- A claim waiting on the panel dots the Daily icon until opened.
	end
end
remotes.StreakSync.OnClientEvent:Connect(function(view)
	if view.ready then
		table.insert(cues, Cues.dot(`daily:{view.day}`, "menu:daily"))
		topbar.sync()
		local claim = StreakPanel.lines(view, StreakPanel.STRINGS).claim
		note("daily", `{Rules.MENU_TEXT.daily}: {claim}`, nil, 6)
	end
end)

-- Starfall Catch (#1807): once the server builds the bowl, StarfallMount draws its drops,
-- the catch HUD and the vent lift from the hub's "catch" Sync.
if Rules.minigames(Config).gust then
	task.spawn(function()
		local bowl = workspace:WaitForChild("StarfallBowl", 60)
		if bowl then
			require(script.StarfallMount).mount(env, remotes, bowl :: Model)
		end
	end)
end

-- Kite Race (#888): the pad joins you; while racing the client predicts its own run at spec
-- speed (soft-corrected by each RaceSync, hard-snapped past 30 studs), mounts the anchored
-- character on the course, and steers lanes/heights with Actions binds or a swipe on phones
-- — the server still owns hits, places and the podium.
local raceSpec = Rules.minigames(Config).race
if raceSpec then
	local raceSync = remotes:WaitForChild("RaceSync") :: RemoteEvent
	local steerRemote = remotes:WaitForChild("RaceSteer") :: RemoteEvent
	local course = workspace:WaitForChild("World"):WaitForChild("Minigames"):WaitForChild("Race")
	local pad = course:WaitForChild("RacePad") :: BasePart
	local origin = pad.CFrame * CFrame.new(40, 60, 0) -- World.race's start offset
	local laneStep = course:GetAttribute("LaneStep") :: number
	local altStep = course:GetAttribute("AltStep") :: number
	local runService = game:GetService("RunService")
	local racing, dist = false, 0
	local steerKeys: (boolean) -> () -- set below: binds WASD and arrows only during a race
	local lane, alt = (raceSpec.lanes + 1) // 2, 1 -- the server's start grid
	local laneShown, altShown, slow, boost = lane, alt, false, false

	local function rootPart(): BasePart?
		return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart
	end
	-- The live place pill under the goal line, and the podium pop-up on your finish.
	local raceLine = make("TextLabel", { TextScaled = true, Visible = false }, gui, Slots.raceLine)
	raceLine.BackgroundTransparency = 0
	make("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 22 }, raceLine)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, raceLine)
	local raceWon = make("TextLabel", {
		TextScaled = true,
		TextWrapped = true,
		Visible = false,
	}, gui, Slots.toast)
	raceWon.BackgroundTransparency = 0
	raceWon.TextColor3 = Color3.new(1, 1, 1)
	make("UITextSizeConstraint", { MinTextSize = 14 }, raceWon)
	make("UICorner", { CornerRadius = UDim.new(0, 20) }, raceWon)
	make("UIStroke", { Thickness = 4 }, raceWon)
	local shownPlace = 0 -- the podium card flashes once per round
	raceSync.OnClientEvent:Connect(function(state)
		if state.phase == "lobby" then
			note("race", string.format(Rules.RACE_TEXT.lobby, math.ceil(state.left)))
		elseif state.phase == "racing" and not racing then
			note("race", Rules.RACE_TEXT.go, nil, 3) -- the flag drops once
		elseif state.phase ~= "racing" then
			note("race", nil)
		end
		if state.phase == "racing" then
			if not racing then
				racing, dist = true, 0
				steerKeys(true)
				local root = rootPart()
				if root then
					root.Anchored = true -- the kite carries you; physics off for the run
				end
			end
			if state.you then
				local gap = state.you.dist - dist
				dist += if math.abs(gap) > 30 then gap else gap * 0.4
				lane, alt = state.you.lane, state.you.alt
				slow, boost = state.you.slow, state.you.boost
				local rank = 1
				for i, row in state.board or {} do
					if row.player == player then
						rank = i
					end
				end
				raceLine.Text = string.format(Rules.RACE_TEXT.place, rank, #(state.board or {}))
					.. " "
					.. string.format(Rules.RACE_TEXT.progress, math.floor(dist), raceSpec.course)
				raceLine.BackgroundColor3 = if state.you.slow
					then Color3.fromHex("#b02a37")
					elseif state.you.boost then Color3.fromHex("#2a8c4a")
					else shade
				raceLine.Visible = true
				if state.you.place and state.you.place ~= shownPlace then
					shownPlace = state.you.place
					local pot = Rules.racePrizes(Config)
					local label = Rules.RACE_TEXT.podium[state.you.place] or `{state.you.place}th`
					local prize = pot.prizes[state.you.place]
					raceWon.Text = if prize
						then string.format(Rules.RACE_TEXT.win, label, prize, pot.currency)
						else label
					raceWon.BackgroundColor3 = if state.you.place <= #pot.prizes
						then Color3.fromHex(env.theme.accent)
						else shade
					raceWon.Visible = true
					task.delay(4, function()
						raceWon.Visible = false
					end)
				end
			end
		elseif racing then
			racing = false
			steerKeys(false)
			raceLine.Visible, shownPlace = false, 0
			local root = rootPart()
			if root then
				root.Anchored = false -- back on the pad when the round ends
				player.Character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
			end
		end
	end)

	-- Steering intents: absolute lane/height; the server clamps the same bounds.
	local function steer(dl: number, da: number)
		if racing then
			lane = math.clamp(lane + dl, 1, raceSpec.lanes)
			alt = math.clamp(alt + da, 0, 2)
			steerRemote:FireServer(lane, alt)
		end
	end
	local function bind(name: string, keys: { any }, pad_: { any }, dl: number, da: number)
		Actions.bind(ContextActionService, name, {
			title = Rules.RACE_TEXT.title, -- the touch button is suppressed (swipe steers)
			keyboard = keys,
			gamepad = pad_,
			menu = true,
		}, function(state)
			if state == Enum.UserInputState.Begin then
				steer(dl, da)
			end
		end)
	end
	-- Bound only while racing: a bound action sinks its keys, so binding these for good took
	-- WASD and the arrows from walking everywhere else.
	local STEER = { "RaceLaneLeft", "RaceLaneRight", "RaceAltUp", "RaceAltDown" }
	steerKeys = function(on: boolean)
		if not on then
			for _, name in STEER do
				Actions.unbind(ContextActionService, name)
			end
			return
		end
		bind(
			"RaceLaneLeft",
			{ Enum.KeyCode.A, Enum.KeyCode.Left },
			{ Enum.KeyCode.DPadLeft },
			-1,
			0
		)
		bind(
			"RaceLaneRight",
			{ Enum.KeyCode.D, Enum.KeyCode.Right },
			{ Enum.KeyCode.DPadRight },
			1,
			0
		)
		bind("RaceAltUp", { Enum.KeyCode.W, Enum.KeyCode.Up }, { Enum.KeyCode.DPadUp }, 0, 1)
		bind("RaceAltDown", { Enum.KeyCode.S, Enum.KeyCode.Down }, { Enum.KeyCode.DPadDown }, 0, -1)
	end
	UserInputService.TouchSwipe:Connect(function(direction)
		if direction == Enum.SwipeDirection.Left then
			steer(-1, 0)
		elseif direction == Enum.SwipeDirection.Right then
			steer(1, 0)
		elseif direction == Enum.SwipeDirection.Up then
			steer(0, 1)
		else
			steer(0, -1)
		end
	end)

	runService.RenderStepped:Connect(function(dt)
		if not (racing and rootPart()) then
			return
		end
		local pace = raceSpec.speed * (slow and 0.5 or boost and 1.5 or 1)
		dist = math.min(raceSpec.course, dist + pace * dt)
		laneShown += (lane - laneShown) * math.min(1, dt * 6)
		altShown += (alt - altShown) * math.min(1, dt * 6)
		player.Character:PivotTo(
			origin
				* CFrame.new(
					dist,
					altShown * altStep + 3,
					(laneShown - (raceSpec.lanes + 1) / 2) * laneStep
				)
		)
	end)
end

-- Tangle duel duelBar (#852 G): on TangleSync "start" a marker swings across a bar on the
-- server clock (TangleDuel.marker, the server's own maths); one tap sends TangleTap and
-- freezes the marker where you tapped; "over" names the winner. The server judges the tap.
if Config.tangle then
	local tangleSync = remotes:WaitForChild("TangleSync") :: RemoteEvent
	local tapRemote = remotes:WaitForChild("TangleTap") :: RemoteEvent
	local text = Rules.TANGLE_TEXT
	local duelBar = make(
		"TextButton",
		{ Text = "", AutoButtonColor = false, Visible = false },
		gui,
		Slots.tangleBar
	)
	duelBar.BackgroundColor3 = shade
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, duelBar)
	make("UIStroke", { Thickness = 4 }, duelBar)
	local centre = make("Frame", { BackgroundColor3 = Color3.fromHex(env.theme.accent) }, duelBar)
	centre.AnchorPoint, centre.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5) -- device-check: ignore (inside the bar)
	centre.Size = UDim2.fromScale(0.16, 0.8) -- device-check: ignore (inside a slot-placed bar)
	local marker = make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1) }, duelBar)
	marker.AnchorPoint, marker.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.03, 1.1) -- device-check: ignore
	local started: number?, tapped = nil, false
	local function tap()
		if started and not tapped then
			tapped = true
			tapRemote:FireServer()
		end
	end
	-- Bound only while a duel is open, like the race steering keys, so F and ButtonR2 stay free
	-- the rest of the time. The bar itself is the touch target.
	local function tapKeys(on: boolean)
		if not on then
			Actions.unbind(ContextActionService, "TangleTap")
			return
		end
		Actions.bind(ContextActionService, "TangleTap", {
			title = text.tap,
			keyboard = { Enum.KeyCode.F },
			gamepad = { Enum.KeyCode.ButtonR2 },
			menu = true,
		}, function(state)
			if state == Enum.UserInputState.Begin then
				tap()
			end
		end)
	end
	local function close()
		started, duelBar.Visible = nil, false
		tapKeys(false)
		note("tangle", nil)
	end
	duelBar.Activated:Connect(tap)
	game:GetService("RunService").RenderStepped:Connect(function()
		if started and not tapped then
			local t = workspace:GetServerTimeNow() - started
			if t > Config.tangle.window then
				close()
				return
			end
			marker.Position = UDim2.fromScale(TangleDuel.marker(Config.tangle, t), 0.5) -- device-check: ignore (inside the bar)
		end
	end)
	tangleSync.OnClientEvent:Connect(function(state)
		if state.state == "start" then
			local rival = Players:GetPlayerByUserId(state.with)
			started, tapped, duelBar.Visible = state.start, false, true
			tapKeys(true)
			note(
				"tangle",
				string.format(text.start, if rival then rival.DisplayName else "?")
					.. " "
					.. text.tap
			)
		elseif state.state == "over" then
			close()
			local winner = state.winner and Players:GetPlayerByUserId(state.winner)
			local line = if state.winner == player.UserId
				then string.format(text.won, math.floor(state.breeze or 0))
				elseif state.winner then string.format(
					text.lost,
					if winner then winner.DisplayName else "?"
				)
				else text.tie
			note("tangle", line, nil, 4)
		end
	end)
end

-- Kite Dive (#1167, spec dive): DiveSync drives the flight, its feel and the HUD (client/ui/Dive*);
-- the server samples the dive, grades the flare and pays. No new main-chunk locals (#1157).
if (Config :: any).dive then
	require(script.ui.DiveMount)(env, {
		config = Config,
		sfx = sfx,
		settings = function()
			return settings
		end,
	})
end

-- Critter Defence (#1611): DefenceSync drives the run HUD; the pad's prompt joins.
if Rules.minigames(Config).defence then
	require(script.DefenceView).mount(env, remotes, workspace)
end

local hint = Fit.apply(OnboardingHint.mount(gui, player, nil, MinigameSession.ATTR), Slots.hint) -- hints yield to a minigame (#1761)
dress(hint, HUE.train)
require(script.ui.TourPointer).mount(env, { -- the first-time tour's paper hand (#1213)
	hint = hint,
	cards = { shop = shopCard, pets = petsCard },
	watch = { pets },
	skip = function()
		remotes.SkipTour:FireServer()
	end,
	targets = {
		train = function()
			return trainButton
		end,
		shop = function()
			return shopButton
		end,
		pets = function()
			return env.critters
		end,
		upgrade = function()
			return upgrade
		end,
		egg = function()
			return egg
		end,
		pet = function() -- the first critter not yet equipped (refreshPets orders them 1)
			for _, cell in pets:GetChildren() do
				if cell:IsA("TextButton") and cell.LayoutOrder == 1 then
					return cell
				end
			end
			return nil
		end,
		zone = function() -- zoneItems holds the paid zones: the first in spec order
			for _, paid in Config.zones do
				if zoneItems[paid.id] then
					return zoneItems[paid.id].item.buy
				end
			end
			return nil
		end,
	},
})
-- The Goal hints setting hides the goal rail and hint line; unparenting keeps their own
-- updates from showing them again. The first-time tour's steps (#1213) show either way.
applyHints = function()
	local home = if settings.goalHints == true then gui else nil
	hint.Parent = if player:GetAttribute("OnboardingStep") ~= nil then gui else home
	for _, slot in slots do
		slot.frame.Parent = home
	end
end
player:GetAttributeChangedSignal("OnboardingStep"):Connect(function() -- Onboarding.STEP
	applyHints()
end)
applyHints()
-- Boss and event cutscenes (#1216): the keep descending, the Wurm (dune place) and a rebirth.
task.spawn(require(script.Cutscenes).mount, {
	remotes = remotes,
	reduced = env.reducedMotion,
	layer = layers.get("Transition"),
	hide = { gui, layers.get("Panels") },
	safe = gui,
	camera = env.camera,
	fx = env.fx,
})
-- Island cutscenes (#1215): the first-join fly-over and each zone unlock, once per save.
require(script.IslandCutscenes).mount(env)
-- client/MiniMapHud (#1200) is not mounted: the compass strip was clutter (Persia, 12-26).
layers.mount(player:WaitForChild("PlayerGui"))
