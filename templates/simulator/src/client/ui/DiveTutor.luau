--!strict
-- Kite Dive's first-run tutor (#1756 V4): TutorOverlay plus the guided run's ResultCard.
local PaperPanel = require("./PaperPanel")
local ResultCard = require("./ResultCard")
local TutorOverlay = require("./TutorOverlay")

local DiveTutor = {}
local FLARE = table.freeze({
	touch = "Tap Open kite before landing",
	gamepad = "Press A or R2 before landing",
	keyboard = "Press Space or F before landing",
})
-- The step's line for the input in hand; uncoached steps keep TutorialScript's copy.
function DiveTutor.line(step: any, input: string?): string
	return if step.id == "flare" then FLARE[input or "keyboard"] or FLARE.keyboard else step.text
end

function DiveTutor.mount(d: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Sim, remotes = ReplicatedStorage.Simulator, ReplicatedStorage:WaitForChild("Remotes")
	local Rules, Session = require(Sim.Rules), require(Sim.MinigameSession)
	local Device = require(ReplicatedStorage.Framework.device.Device)
	local layer, phone = d.layer("Game"), d.phone()
	local overlay = TutorOverlay.mount({
		rbx = d.rbx,
		Theme = d.Theme,
		tokens = d.tokens,
		motion = d.motion,
		phone = phone,
		Fit = { apply = d.fit },
		slot = d.slots.mgTutor,
		layer = layer,
	})
	local card = ResultCard.mount({
		rbx = d.rbx,
		theme = d.Theme,
		motion = d.motion,
		delay = d.delay,
		tap = function(button, fn)
			button.Activated:Connect(fn)
		end,
		panel = function(title)
			return PaperPanel.new(
				{ rbx = d.rbx, theme = d.Theme, close = Rules.HUD_TEXT.close, phone = phone },
				{ title = title }
			)
		end,
		Fit = { apply = d.fit },
		slot = d.slots.mgResult,
		layer = layer,
		fmt = d.abbreviate,
		text = Session.RESULT_TEXT,
		phone = phone,
		landscape = true,
	})
	remotes:WaitForChild("TutorialSync").OnClientEvent:Connect(function(payload)
		local step = payload and payload.step
		if payload.active == "dive" and step then
			local shown = table.clone(step)
			shown.text = DiveTutor.line(shown, Device.read().preferred)
			overlay.render(shown)
		else
			overlay.render(nil)
		end
	end)
	local intent = remotes:WaitForChild("MinigameIntent")
	local function send(what)
		return function()
			intent:FireServer(what)
		end
	end
	remotes:WaitForChild("MinigameResult").OnClientEvent:Connect(function(result)
		if result and result.id == "dive" then
			card.play(result, { again = send("again"), leave = send("leave") })
		end
	end)
end

return DiveTutor
