--!strict
-- The dune place's client (#1017, #1164): init.client calls start when publish.eventPlaceIds.dune
-- names this place, as it runs AfkHud on the AFK island. Wires DuneHud, DuneCards and DuneStore
-- and returns the HUD (init.client moves the Wurm with it). Kept out of init.client, whose main
-- chunk sits near Luau's 200-register limit (#1157).
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Config = require(ReplicatedStorage.Simulator.Config)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Rules = require(ReplicatedStorage.Simulator.Rules)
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
		TweenInfo = TweenInfo,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
	}
	-- The #1132 Motion gate (reduced motion skips the press) and the hub's kite menu buttons.
	local motion = require(script.Parent.ui.Motion).new({
		tweens = game:GetService("TweenService"),
		TweenInfo = TweenInfo,
		Enum = Enum,
		Instance = Instance,
		Spring = require(ReplicatedStorage.Framework.Spring),
		reducedMotion = function()
			return game:GetService("GuiService").ReducedMotionEnabled
		end,
		onStep = function(fn)
			local c = game:GetService("RunService").PreRender:Connect(fn)
			return function()
				c:Disconnect()
			end
		end,
	})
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
	local hud = require(script.Parent.DuneHud).start({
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
		event = dune,
		now = function()
			return workspace:GetServerTimeNow()
		end,
		slots = Slots,
		rbx = rbx,
		theme = require(ReplicatedStorage.Simulator.Theme),
		phone = require(ReplicatedStorage.Framework.device.Device).read().smallScreen,
		motion = motion,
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
		phone = require(ReplicatedStorage.Framework.device.Device).read().smallScreen,
		rules = Rules,
		slots = Slots,
		remotes = remotes,
		fit = fit,
		bind = bind,
	})
	require(script.Parent.DuneStore).start({
		cards = cards,
		hud = hud,
		rules = Rules,
		event = dune,
		slots = Slots,
		remotes = remotes,
		player = player,
		onAttr = function(who, attr, fn)
			who:GetAttributeChangedSignal(attr):Connect(fn)
		end,
		bind = bind,
	})
	remotes:WaitForChild("DuneReady"):FireServer() -- every listener is up: replay the state
	task.spawn(function()
		while true do
			task.wait(1)
			hud.tick()
		end
	end)
	return hud
end

return DuneClient
