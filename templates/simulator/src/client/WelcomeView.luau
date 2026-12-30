-- The #1187 welcome-back card: the held away pay counts up, claimed with one intent.
-- The server's Hooks "welcome" (the held pay) and "welcomePaid" (it paid) reach it through
-- env.welcome; Return and ButtonA claim, and the card's claim tab is the touch target.
-- Moved out of init.client.luau (#1756 split): init mounts it with env; card(env) builds the
-- WelcomeCard on its paper panel and counter, hidden on the Panels layer in the welcome slot.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Framework.device.Actions)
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

function WelcomeView.mount(env: any): any
	local remotes, pills, sfx = env.remotes, env.pills, env.sfx
	local currency = Config.train.currency
	local card = WelcomeView.card(env) -- built hidden on the Panels layer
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
	return card -- init adds its root to roots, so PadNav lands on Claim
end

return WelcomeView
