--!strict
-- The dune place's client (#1017, #1164): init.client calls start when publish.eventPlaceIds.dune
-- names this place, as it runs AfkHud on the AFK island. Wires DuneHud, DuneCards and DuneStore
-- and returns the HUD (init.client moves the Wurm with it). Kept out of init.client, whose main
-- chunk sits near Luau's 200-register limit (#1157).
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Accessibility = require(ReplicatedStorage.Framework.Accessibility)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Config = require(ReplicatedStorage.Simulator.Config)
local Effects = require(ReplicatedStorage.Simulator.Effects)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Sfx = require(ReplicatedStorage.Framework.Sfx)
local Slots = require(ReplicatedStorage.Simulator.Slots)

local DuneClient = {}

function DuneClient.start(player: Player, remotes: any): any
	local dune = (Rules.eventView(Config, "dune") :: any).event
	local spice: any = player:WaitForChild("leaderstats"):WaitForChild(dune.currency)
	local rbx = { -- one table for every module: each reads only what it needs
		Instance = Instance,
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = Color3,
		Enum = Enum,
		Font = Font,
		NumberRange = NumberRange,
		NumberSequence = NumberSequence,
		TweenInfo = TweenInfo,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
	}
	-- The saved settings reach the dune too (#1164): Dune's onPlayerAdded pushes them, so the
	-- cue bus's mute/volumes and the reduced-motion/Lite gates match the hub's. `sfx` mounts
	-- here because init.client's own player sits past this place's early return.
	local settings = Accessibility.defaults()
	-- The #1132 Motion gate (reduced motion skips the press) and the hub's kite menu buttons.
	local motion = require(script.Parent.ui.Motion).new({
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
	-- PlayerKites' juice (flutter, tail wave, rebirth sparkles) follows this gate too —
	-- the same hand-off the hub and the AFK place make (#1569, the #1164 dune leg).
	require(script.Parent.KiteWorld).use(motion)
	-- The thermals' SpiceDust emitters are server-built, so the hub's gate never reaches them
	-- here: the same WorldFx mount drops them under Lite and reduced motion (#1569).
	require(script.Parent.WorldFx).mount(
		motion,
		require(ReplicatedStorage.Framework.device.Device),
		game:GetService("CollectionService"),
		game:GetService("RunService").PreRender,
		require(script.Parent.WorldFx).live() -- Full's budget by graphics level (#1569)
	)
	local sfx = Sfx.new({ Instance = Instance }, game:GetService("SoundService"), function()
		return settings
	end)
	local quality = UserSettings():GetService("UserGameSettings")
	local function applySettings(next: any)
		settings = next
		sfx.sync()
		motion.setLite(Effects.lite(next.effects, quality.SavedQualityLevel.Name))
	end
	-- The join push is queued until the first listener connects (#340), so this still lands.
	remotes:WaitForChild("AccessibilitySync").OnClientEvent:Connect(applySettings)
	applySettings(settings) -- Lite from the device's own level until the push arrives
	quality:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
		motion.setLite(Effects.lite(settings.effects, quality.SavedQualityLevel.Name))
	end)
	local look = (Config :: any).theme or {}
	local ui = {
		rbx = rbx,
		theme = require(ReplicatedStorage.Framework.Theme).fromSpec(
			{ primary = look.primary or "#4dabf7", accent = look.accent or "#ffd43b" },
			require(ReplicatedStorage.Framework.Style).forAudience(Config.style, Config.audience)
		),
		tweens = game:GetService("TweenService"),
		reducedMotion = function()
			return not motion.enabled()
		end,
	}
	local function bind(b: any, fn: () -> ())
		b.Activated:Connect(fn)
	end
	local function fit(node: any, at: any, i: number?)
		Fit.apply(node, at, i)
	end
	local wurm: any -- built below, once the HUD is up
	-- The #1132 FxPool: the ring Highlight, the hit burst and its "-1" pop, inside the budget.
	local fx = require(script.Parent.ui.FxPool).new({
		Instance = Instance,
		motion = motion,
		rbx = rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		billboards = player:WaitForChild("PlayerGui"),
		delay = task.delay,
		budget = require(script.Parent.WorldFx).live().budget, -- fewer burst particles at low levels
	})
	local hud = require(script.Parent.DuneHud).start({
		roar = function() -- every surfacing: the cue is silent until its asset lands
			sfx.play("wurmRoar")
		end,
		hit = function(lost)
			local now = workspace:GetServerTimeNow()
			fx.particles(wurm.burst(now), 8)
			fx.pop(wurm.head, string.format(Rules.DUNE_TEXT.hit, lost))
			if motion.enabled() then -- a short camera shake, after the camera's own update
				local RunService = game:GetService("RunService")
				RunService:BindToRenderStep(
					"WurmShake",
					Enum.RenderPriority.Camera.Value + 1,
					function()
						local jolt = math.noise(os.clock() * 30) * 0.02
						workspace.CurrentCamera.CFrame *= CFrame.Angles(jolt, jolt * 0.5, 0)
					end
				)
				task.delay(0.3, RunService.UnbindFromRenderStep, RunService, "WurmShake")
			end
		end,
		keys = function(name, title, key, pad, fn)
			Actions.bind(ContextActionService, name, {
				title = title,
				keyboard = { key },
				gamepad = { pad },
				menu = true, -- the HUD's own pill is the touch button
			}, function(state)
				if state == Enum.UserInputState.Begin then
					fn()
				end
			end)
		end,
		rules = Rules,
		fight = require(ReplicatedStorage.Simulator.WurmFight),
		event = dune,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		slots = Slots,
		rbx = rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		phone = require(ReplicatedStorage.Framework.device.Device).read().smallScreen,
		motion = motion,
		surfaced = function() -- "Ride me!" over the nearest thermal for the callout's 10 s
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local dunes = workspace:FindFirstChild("DuneCloud")
			local thermals = dunes and dunes:FindFirstChild("Thermals")
			local best, far = nil, math.huge
			for _, column in if thermals and root then thermals:GetChildren() else {} do
				local away = if column:IsA("BasePart")
					then (column.Position - (root :: any).Position).Magnitude
					else math.huge
				if column.Name == "Thermal" and away < far then
					best, far = column, away
				end
			end
			if best then
				local sign = Instance.new("BillboardGui")
				sign.Name, sign.AlwaysOnTop, sign.Adornee = "RideMe", true, best
				sign.Size = UDim2.fromScale(8, 3) -- Billboard: studs, scaled with distance
				local words = Instance.new("TextLabel")
				words.Size, words.BackgroundTransparency = UDim2.fromScale(1, 1), 1
				words.Text, words.TextScaled = Rules.DUNE_TEXT.rideMe, true -- Billboard sign
				words.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
				words.TextColor3, words.TextStrokeTransparency = Color3.new(1, 1, 1), 0
				words.Parent, sign.Parent = sign, player:WaitForChild("PlayerGui")
				task.delay(10, sign.Destroy, sign)
			end
		end,
		kite = function(name, label)
			local PaperUi = require(ReplicatedStorage.Framework.PaperUi)
			local wrap, b = PaperUi.kiteButton(ui, { name = name, text = label, under = true })
			return wrap, b
		end,
		remotes = remotes,
		into = player:WaitForChild("PlayerGui"),
		balance = function()
			return spice.Value
		end,
		onBalance = function(fn)
			spice.Changed:Connect(fn)
		end,
		bind = bind,
		fit = fit,
		wear = function(node, name, wrap, kite) -- #1194: the dune buttons' paper-cut medallions
			local icon = require(script.Parent.ui.MenuIcons).attach({
				rbx = rbx,
				iconArt = require(script.Parent.ui.IconArt),
				icons = require(ReplicatedStorage.Simulator.Icons),
				art = {
					rbx = rbx,
					motion = motion,
					theme = require(ReplicatedStorage.Simulator.Theme),
				},
			}, { button = node, name = name, wrap = wrap, kite = kite })
			if node:IsA("GuiButton") then
				node.Activated:Connect(icon.bump)
			end
		end,
	})
	local cards = require(script.Parent.DuneCards).start({
		hud = hud,
		rbx = rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		icons = require(ReplicatedStorage.Simulator.Icons),
		iconArt = require(script.Parent.ui.IconArt),
		phone = require(ReplicatedStorage.Framework.device.Device).read().smallScreen,
		rules = Rules,
		slots = Slots,
		remotes = remotes,
		fit = fit,
		bind = bind,
	})
	local critterView = require(script.Parent.ui.CritterView).new({
		rbx = rbx,
		fx = fx,
		models = ReplicatedStorage:FindFirstChild("PetMeshes"),
	})
	local store = require(script.Parent.DuneStore).start({
		cards = cards,
		hud = hud,
		rules = Rules,
		fight = require(ReplicatedStorage.Simulator.WurmFight),
		event = dune,
		slots = Slots,
		remotes = remotes,
		player = player,
		rbx = rbx,
		view = critterView,
		onAttr = function(who, attr, fn)
			who:GetAttributeChangedSignal(attr):Connect(fn)
		end,
		bind = bind,
	})
	-- The compass strip (#1200): the dune's thermals and mesa chests on a paper tape, top-right.
	require(script.Parent.MiniMapHud).mount(
		{ rbx = rbx, motion = motion },
		hud.gui,
		remotes,
		Slots.duneCompass
	)
	remotes:WaitForChild("DuneReady"):FireServer() -- every listener is up: replay the state
	task.spawn(function()
		while true do
			task.wait(1)
			hud.tick()
		end
	end)
	-- The Wurm moves locally every frame along the server's own path, only while it erupts; the
	-- Highlight marks the ring nearest you.
	wurm = require(script.Parent.WurmView).new({
		rbx = rbx,
		path = require(ReplicatedStorage.Simulator.WurmPath),
		into = workspace,
		every = dune.wurm.every,
		rings = dune.wurm.rings or 4,
		reach = dune.wurm.reach or 8,
		lively = motion.enabled,
		highlight = function()
			return fx.lease("highlight")
		end,
		models = ReplicatedStorage:FindFirstChild("WurmMeshes"),
	})
	game:GetService("RunService").RenderStepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local focus = if root and root:IsA("BasePart") then root.Position else nil
		wurm.step(now, Rules.wurm(dune, now) == "erupt" and not hud.beaten(), focus)
		store.spin(now) -- the shop's preview turns with the same frame loop
	end)
	return hud
end

return DuneClient
