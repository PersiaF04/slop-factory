-- Starfall Catch's first-run coach (#1756): TutorialSync steps through ui/TutorOverlay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarfallTutor = {}
function StarfallTutor.mount(env: any, remotes: any, view: any)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local overlay = require(script.Parent.ui.TutorOverlay).mount({
		rbx = env.rbx,
		Theme = require(Sim.Theme),
		tokens = require(Sim.Theme).base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slot = require(Sim.Slots).mgTutor,
		layer = env.layers.get("Game"),
		place = require(Sim.Tour).place,
		input = function()
			return Device.read().preferred
		end,
		world = function(name: string)
			return if name == "nextStar" then view.nextTarget() else nil
		end,
		project = function(pos: Vector3): (number, number, boolean)
			local cam = workspace.CurrentCamera
			if not cam then
				return 0, 0, false
			end
			local p, on = cam:WorldToViewportPoint(pos)
			return p.X, p.Y, on
		end,
		onFrame = function(fn: () -> ())
			return RunService.RenderStepped:Connect(fn)
		end,
		idle = env.idle,
	})
	remotes:WaitForChild("TutorialSync").OnClientEvent:Connect(function(state: any)
		overlay.render(if state.active == "gust" then state.step else nil)
	end)
end
return StarfallTutor
