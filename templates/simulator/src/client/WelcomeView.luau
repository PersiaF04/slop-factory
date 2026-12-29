-- The #1187 welcome-back card: the held away pay counts up, claimed with one intent.
-- Moved out of init.client.luau (#1756 split): card(env) builds the WelcomeCard on its paper
-- panel and counter, hidden on the Panels layer in the welcome slot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Simulator.Config)
local Device = require(ReplicatedStorage.Framework.device.Device)
local Fit = require(ReplicatedStorage.Framework.device.Fit)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Slots = require(ReplicatedStorage.Simulator.Slots)
local WelcomeBack = require(ReplicatedStorage.Simulator.WelcomeBack)

local WelcomeView = {}

function WelcomeView.card(env: any)
	local ui = script.Parent.ui
	local Counter, PaperPanel = require(ui.Counter), require(ui.PaperPanel)
	local motion, layers, currency = env.motion, env.layers, Config.train.currency
	local Tokens = require(ReplicatedStorage.Simulator.Theme)
	local phone = Device.read().smallScreen
	local card = require(ui.WelcomeCard).new({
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
					return require(ui.IconArt).new(
						{ rbx = env.rbx, motion = motion, theme = Tokens },
						art
					)
				end,
			}, { currency = currency })
		end,
		parts = require(ui.WelcomeParts).new({
			rbx = env.rbx,
			theme = Tokens,
			phone = phone,
		}),
	}, { theme = Tokens, rules = WelcomeBack })
	card.root.Parent = layers.get("Panels")
	Fit.apply(card.root, Slots.welcome)
	return card
end

return WelcomeView
