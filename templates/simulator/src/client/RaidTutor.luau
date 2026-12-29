--!strict
-- Sovereign Raid's first-hit tutor (#1756): the shared TutorOverlay points at the practice
-- plate, input appears beside the plate, and the ResultCard finishes the locked run.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local RaidTutor = {}
function RaidTutor.mount(env: any, d: any)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Rules, Slots = require(Sim.Rules), require(Sim.Slots)
	local TutorialScript, Tour = require(Sim.TutorialScript), require(Sim.Tour)
	local Actions, Device = require(Framework.device.Actions), require(Framework.device.Device)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function world(name: string): Vector3?
		local site = workspace:FindFirstChild("SkyFortressRaid")
		local shield = site and site:FindFirstChild("PracticeShield")
		local pad = shield and shield:FindFirstChild(name)
		return pad and (pad :: BasePart).Position
	end
	local function nearPad(): boolean
		local char = Players.LocalPlayer and Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local padPos = world("ShieldPad1")
		local delta = root and padPos and root.Position - padPos
		return delta ~= nil and delta.X ^ 2 + delta.Z ^ 2 <= 64 and math.abs(delta.Y) < 8
	end
	local overlayDeps = table.clone(d)
	overlayDeps.slot, overlayDeps.place, overlayDeps.world = Slots.mgTutor, Tour.place, world
	overlayDeps.project = function(pos: Vector3)
		local point, on = workspace.CurrentCamera:WorldToViewportPoint(pos)
		return point.X, point.Y, on
	end
	overlayDeps.onFrame = function(fn: () -> ())
		return RunService.RenderStepped:Connect(fn)
	end
	local overlay = require(script.Parent.ui.TutorOverlay).mount(overlayDeps)
	local tap = remotes:WaitForChild("RaidTap") :: RemoteEvent
	local bound = false
	local function bind(on: boolean)
		if on == bound then
			return
		end
		bound = on
		if not on then
			return Actions.unbind(ContextActionService, "RaidHit")
		end
		Actions.bind(ContextActionService, "RaidHit", {
			title = d.Hud.TEXT.hit,
			keyboard = { Enum.KeyCode.F },
			gamepad = { Enum.KeyCode.ButtonR2 },
		}, function(state)
			if state == Enum.UserInputState.Begin then
				tap:FireServer(false)
			end
		end)
	end
	task.spawn(function() -- the Hit key/button belongs beside the practice pad, not everywhere
		while true do
			bind(nearPad())
			task.wait(0.5)
		end
	end);
	(remotes:WaitForChild("TutorialSync") :: RemoteEvent).OnClientEvent:Connect(function(payload)
		local on = payload and payload.active == "raid"
		local step = payload and payload.step
		if step then
			local scripted = (TutorialScript.steps("raid") :: any)[step.index] or step
			step.text = TutorialScript.text(scripted, Device.read().preferred)
		end
		overlay.render(if on then step else nil)
	end)
	local cardDeps = table.clone(d)
	cardDeps.theme, cardDeps.text, cardDeps.close =
		d.Theme, require(Sim.MinigameSession).RESULT_TEXT, Rules.HUD_TEXT.close
	cardDeps.slot, cardDeps.layer = Slots.mgResult, env.layers.get("Panels")
	cardDeps.landscape, cardDeps.coinFly = not d.stacked, env.coinFly
	cardDeps.tap = function(button: GuiButton, fn: () -> ())
		return button.Activated:Connect(fn)
	end
	cardDeps.panel = function(title: string)
		return require(script.Parent.ui.PaperPanel).new(cardDeps, { title = title })
	end
	local card = require(script.Parent.ui.ResultCard).mount(cardDeps)
	local intent = remotes:WaitForChild("MinigameIntent") :: RemoteEvent
	local function send(what: string)
		return function()
			intent:FireServer(what)
		end
	end
	(remotes:WaitForChild("MinigameResult") :: RemoteEvent).OnClientEvent:Connect(function(result)
		if result and result.id == "raid" then
			card.play(result, { again = send("again"), leave = send("leave") })
		end
	end)
end
return RaidTutor
