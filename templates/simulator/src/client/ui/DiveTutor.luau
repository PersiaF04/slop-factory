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
function DiveTutor.line(step: any, input: string?): string
	return if step.id == "flare" then FLARE[input or "keyboard"] or FLARE.keyboard else step.text
end

function DiveTutor.mount(d: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Sim, remotes = ReplicatedStorage.Simulator, ReplicatedStorage:WaitForChild("Remotes")
	local Rules, Session, Tour = require(Sim.Rules), require(Sim.MinigameSession), require(Sim.Tour)
	local Device = require(ReplicatedStorage.Framework.device.Device)
	local layer, phone = d.layer("Game"), d.phone()
	local ui = table.clone(d)
	ui.Fit, ui.layer, ui.phone = { apply = d.fit }, layer, phone
	ui.place = Tour.place
	ui.world = function(name: string)
		local part = workspace:FindFirstChild(name, true)
		return part and (part :: BasePart).Position
	end
	ui.project = function(pos: Vector3)
		local camera = d.camera()
		if not camera then
			return 0, 0, false
		end
		local at, on = camera:WorldToViewportPoint(pos)
		return at.X, at.Y, on
	end
	ui.slot = d.slots.mgTutor
	local overlay = TutorOverlay.mount(ui)
	local cardDeps = table.clone(ui)
	cardDeps.slot = d.slots.mgResult
	cardDeps.theme, cardDeps.fmt, cardDeps.text = d.Theme, d.abbreviate, Session.RESULT_TEXT
	cardDeps.landscape = true
	cardDeps.tap = function(button, fn)
		button.Activated:Connect(fn)
	end
	cardDeps.focus = require("./PadFocus") -- a pad lands on Again
	cardDeps.panel = function(title)
		return PaperPanel.new(
			{ rbx = d.rbx, theme = d.Theme, close = Rules.HUD_TEXT.close, phone = phone },
			{ title = title }
		)
	end
	local card = ResultCard.mount(cardDeps)
	remotes:WaitForChild("TutorialSync").OnClientEvent:Connect(function(payload)
		local step = payload and payload.step
		if payload and payload.active == "dive" and step then
			step.text = DiveTutor.line(step, Device.read().preferred)
			overlay.render(step)
		else
			overlay.render(nil)
		end
	end)
	local go = remotes:WaitForChild("GoMinigame")
	d.sync.OnClientEvent:Connect(function(kind, payload)
		if kind ~= "end" or not (payload and payload.tutorial) or payload.cancelled then
			return
		end
		card.play({
			id = "dive",
			outcome = if payload.landed then "win" else "lose",
			grade = d.text.grade[payload.grade], -- the server's flare grade, rendered
			score = payload.score or 0,
			rewards = { { currency = d.currency, amount = payload.breeze or 0 } },
		}, {
			again = function()
				go:FireServer("dive")
			end,
			leave = function() end,
		})
	end)
end
return DiveTutor
