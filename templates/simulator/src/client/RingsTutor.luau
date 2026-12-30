--!strict
-- Sky Rings' first-run tutor (#1756 G4): TutorOverlay, input-worded copy and ResultCard.
local RingsTutor = {}
local STEER = table.freeze({
	touch = "Drag to look through the ring",
	gamepad = "Tilt the right stick toward the ring",
	keyboard = "Right-drag toward the ring",
})
function RingsTutor.line(step: any, input: string?): string
	return if step.id == "first" then STEER[input or "keyboard"] or STEER.keyboard else step.text
end
function RingsTutor.mount(env: any, remotes: Instance)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme, Slots, Rules = require(Sim.Theme), require(Sim.Slots), require(Sim.Rules)
	local Session = require(Sim.MinigameSession)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local phone, layer = Device.read().smallScreen, env.layers.get("Game")
	local ui = script.Parent.ui
	local overlay = (require(ui.TutorOverlay) :: any).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = phone,
		Fit = Fit,
		slot = Slots.mgTutor,
		layer = layer,
	})
	local function tap(button: GuiButton, fn: () -> ())
		return button.Activated:Connect(fn)
	end
	local function panel(title: string)
		return (require(ui.PaperPanel) :: any).new(
			{ rbx = env.rbx, theme = Theme, close = Rules.HUD_TEXT.close, phone = phone },
			{ title = title }
		)
	end
	local card = (require(ui.ResultCard) :: any).mount({
		rbx = env.rbx,
		theme = Theme,
		motion = env.motion,
		delay = task.delay,
		tap = tap,
		coinFly = env.coinFly,
		panel = panel,
		Fit = Fit,
		slot = Slots.mgResult,
		layer = layer,
		fmt = Rules.abbreviate,
		text = Session.RESULT_TEXT,
		phone = phone,
		landscape = true,
		focus = require(ui.PadFocus), -- a pad lands on Again
	})
	local tutorial = remotes:WaitForChild("TutorialSync") :: RemoteEvent
	tutorial.OnClientEvent:Connect(function(payload)
		local step = payload and payload.step
		if payload and payload.active == "rings" and step then
			local shown = table.clone(step)
			shown.text = RingsTutor.line(shown, Device.read().preferred)
			overlay.render(shown)
		else
			overlay.render(nil)
		end
	end)
	local go = remotes:WaitForChild("GoMinigame") :: RemoteEvent
	local resultSync = remotes:WaitForChild("MinigameResult") :: RemoteEvent
	resultSync.OnClientEvent:Connect(function(result)
		if result and result.id == "rings" then
			card.play(result, {
				again = function()
					go:FireServer("rings")
				end,
				leave = function() end,
			})
		end
	end)
end
return RingsTutor
