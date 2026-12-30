-- MinigameResult (#1756): the live mount for ui/ResultCard; buttons are hub intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PaperPanel = require(script.Parent.PaperPanel)
local ResultCard = require(script.Parent.ResultCard)
local MinigameResult = {}
function MinigameResult.mount(env: any, remotes: any)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme, Rules = require(Sim.Theme), require(Sim.Rules)
	local Session, Slots = require(Sim.MinigameSession), require(Sim.Slots)
	local device = require(Framework.device.Device).read()
	local assets = (require(Sim.Config) :: any).assets
	local phone = device.smallScreen
	local panelEnv = { rbx = env.rbx, theme = Theme, close = Rules.HUD_TEXT.close, phone = phone }
	local card = ResultCard.mount({
		rbx = env.rbx,
		theme = Theme,
		Fit = require(Framework.device.Fit),
		slot = Slots.mgResult,
		layer = env.layers.get("Game"),
		motion = env.motion,
		delay = task.delay,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		coinFly = env.coinFly,
		panel = function(title: string)
			return PaperPanel.new(panelEnv, { title = title, image = assets and assets.paperPanel })
		end,
		fmt = Rules.abbreviate,
		text = Session.RESULT_TEXT,
		phone = phone,
		landscape = device.preset ~= "phonePortrait",
		focus = require(script.Parent.PadFocus), -- a pad lands on Again
	})
	env.resultCard = card -- other flows replay the shared card (the duel's own "over" phase)
	local intent = remotes:WaitForChild("MinigameIntent") :: RemoteEvent
	local function send(what: string)
		return function()
			intent:FireServer(what)
		end
	end
	local go = remotes:WaitForChild("GoMinigame") :: RemoteEvent
	remotes:WaitForChild("MinigameResult").OnClientEvent:Connect(function(result: any)
		if result.card then -- games with their own result UI leave the shared card off
			card.play(result, { again = send("again"), leave = send("leave") })
		elseif result.go then -- a windowed event has no session: Again travels back to it
			card.play(result, {
				again = function()
					go:FireServer(result.go)
				end,
				leave = function() end,
			})
		end
	end)
end
return MinigameResult
