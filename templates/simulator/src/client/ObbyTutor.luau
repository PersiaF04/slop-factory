--!strict
-- Sky Obby's first-climb tutor (#1756): TutorialSync on the shared TutorOverlay,
-- input-worded coach copy, nearest-course world aims, and the shared ResultCard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ObbyTutor = {}

function ObbyTutor.mount(env: any, remotes: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme, Slots, Rules = require(Sim.Theme), require(Sim.Slots), require(Sim.Rules)
	local TutorialScript, Tour = require(Sim.TutorialScript), require(Sim.Tour)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local device, player = Device.read(), Players.LocalPlayer

	-- Every zone clones a SkyObby course: aim at the target in the course nearest the climber.
	local function world(name: string): Vector3?
		local worldRoot = workspace:FindFirstChild("World")
		local zones = worldRoot and worldRoot:FindFirstChild("Zones")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local at = root and (root :: BasePart).Position
		local best, bestD = nil :: BasePart?, math.huge
		for _, area in if zones then zones:GetChildren() else {} do
			local course = area:FindFirstChild("SkyObby")
			local part = course and (course:FindFirstChild(name) :: BasePart?)
			local d = if part and at then (part.Position - at).Magnitude else math.huge
			if part and d < bestD then
				best, bestD = part, d
			end
		end
		return best and best.Position
	end
	local function project(pos: Vector3): (number, number, boolean)
		local point, on = workspace.CurrentCamera:WorldToViewportPoint(pos)
		return point.X, point.Y, on
	end
	local function onFrame(fn: () -> ())
		return RunService.RenderStepped:Connect(fn)
	end

	local overlayDeps = table.clone(env)
	overlayDeps.Theme, overlayDeps.tokens = Theme, Theme.base
	overlayDeps.phone, overlayDeps.Fit = device.smallScreen, Fit
	overlayDeps.slot, overlayDeps.layer = Slots.mgTutor, env.layers.get("Game")
	overlayDeps.place, overlayDeps.world = Tour.place, world
	overlayDeps.project, overlayDeps.onFrame = project, onFrame
	local overlay = require(script.Parent.ui.TutorOverlay).mount(overlayDeps)
	local function stepCopy(step: any): any
		if not step then
			return nil
		end
		local copy = table.clone(step)
		local scriptStep = (TutorialScript.steps("obby") :: any)[copy.index] or copy
		copy.text = TutorialScript.text(scriptStep, Device.read().preferred)
		return copy
	end
	(remotes:WaitForChild("TutorialSync") :: RemoteEvent).OnClientEvent:Connect(function(payload)
		overlay.render(if payload and payload.active == "obby" then stepCopy(payload.step) else nil)
	end)
	local function tap(button: GuiButton, fn: () -> ())
		return button.Activated:Connect(fn)
	end
	local function panel(title: string)
		return require(script.Parent.ui.PaperPanel).new(env, { title = title })
	end
	local cardDeps = table.clone(env)
	cardDeps.theme, cardDeps.Fit, cardDeps.slot = Theme, Fit, Slots.mgResult
	cardDeps.layer, cardDeps.delay, cardDeps.tap = env.layers.get("Panels"), task.delay, tap
	cardDeps.panel, cardDeps.fmt = panel, Rules.abbreviate
	cardDeps.text = require(Sim.MinigameSession).RESULT_TEXT
	cardDeps.phone, cardDeps.landscape = device.smallScreen, device.preset == "phoneLandscape"
	local card = require(script.Parent.ui.ResultCard).mount(cardDeps)
	local go = remotes:WaitForChild("GoMinigame") :: RemoteEvent;
	(remotes:WaitForChild("ObbySync") :: RemoteEvent).OnClientEvent:Connect(function(state)
		if state and state.card then
			card.play(state.card, {
				again = function()
					go:FireServer("obby")
				end,
				leave = function() end,
			})
		end
	end)
end

return ObbyTutor
