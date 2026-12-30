--!strict
-- Sky Obby's first-climb tutor (#1756): TutorialSync on TutorOverlay and ResultCard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ObbyTutor = {}

function ObbyTutor.mount(env: any, remotes: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme, Slots, Rules = require(Sim.Theme), require(Sim.Slots), require(Sim.Rules)
	local TutorialScript, Tour = require(Sim.TutorialScript), require(Sim.Tour)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local device, player = Device.read(), Players.LocalPlayer
	local function world(name: string): Vector3?
		local worldRoot = workspace:FindFirstChild("World")
		local zones = worldRoot and worldRoot:FindFirstChild("Zones")
		local at = player.Character and player.Character:GetPivot().Position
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
	local overlayDeps = table.clone(env)
	overlayDeps.Theme, overlayDeps.tokens = Theme, Theme.base
	overlayDeps.phone, overlayDeps.Fit = device.smallScreen, Fit
	overlayDeps.slot, overlayDeps.layer = Slots.mgTutor, env.layers.get("Game")
	overlayDeps.place, overlayDeps.world = Tour.place, world
	overlayDeps.project = function(pos: Vector3)
		local point, on = workspace.CurrentCamera:WorldToViewportPoint(pos)
		return point.X, point.Y, on
	end
	overlayDeps.onFrame = function(fn: () -> ())
		return game:GetService("RunService").RenderStepped:Connect(fn)
	end
	local overlay = require(script.Parent.ui.TutorOverlay).mount(overlayDeps)
	-- ObbyHint: a few seconds or to the first checkpoint of the first run, then a fade.
	local ObbyHint = require(script.Parent.ObbyHint)
	local gate, last = ObbyHint.new(os.clock), nil
	local function fade()
		local TweenService, info = game:GetService("TweenService"), TweenInfo.new(ObbyHint.FADE)
		for _, gui in overlay.root:GetDescendants() do
			local goal: { [string]: number } = {}
			if gui:IsA("GuiObject") then
				goal.BackgroundTransparency = 1
			end
			if gui:IsA("TextLabel") then
				goal.TextTransparency, goal.TextStrokeTransparency = 1, 1
			elseif gui:IsA("ImageLabel") then
				goal.ImageTransparency = 1
			elseif gui:IsA("UIStroke") then
				goal.Transparency = 1
			end
			if next(goal) then
				TweenService:Create(gui, info, goal):Play()
			end
		end
		task.delay(ObbyHint.FADE, overlay.render, nil)
	end
	local function show(step: any?)
		last = step
		local verdict = gate(step)
		if verdict == "show" then
			overlay.render(step)
			task.delay(ObbyHint.SHOW, function() -- run out the clock if no sync comes
				if last == step then
					show(step)
				end
			end)
		elseif verdict == "fade" then
			fade()
		else
			overlay.render(nil)
		end
	end
	(remotes:WaitForChild("TutorialSync") :: RemoteEvent).OnClientEvent:Connect(function(payload)
		local step = payload and payload.step
		if step then
			step = table.clone(step)
			local scripted = (TutorialScript.steps("obby") :: any)[step.index] or step
			step.text = TutorialScript.text(scripted, Device.read().preferred)
		end
		show(if payload and payload.active == "obby" then step else nil)
	end)
	local cardDeps: any = table.clone(env)
	cardDeps.theme, cardDeps.Fit, cardDeps.slot = Theme, Fit, Slots.mgResult
	cardDeps.layer, cardDeps.delay = env.layers.get("Panels"), task.delay
	cardDeps.fmt, cardDeps.text, cardDeps.close =
		Rules.abbreviate, require(Sim.MinigameSession).RESULT_TEXT, Rules.HUD_TEXT.close
	cardDeps.phone, cardDeps.landscape = device.smallScreen, device.preset == "phoneLandscape"
	cardDeps.tap = function(button: GuiButton, fn: () -> ())
		return button.Activated:Connect(fn)
	end
	cardDeps.panel = function(title: string)
		return require(script.Parent.ui.PaperPanel).new(cardDeps, { title = title })
	end
	cardDeps.focus = require(script.Parent.ui.PadFocus) -- a pad lands on Again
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
