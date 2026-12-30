local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TangleTutor = {}
function TangleTutor.mount(env: any, remotes: any)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local layer = env.layers.get("Game")
	local overlay = require(script.Parent.ui.TutorOverlay).mount({
		rbx = env.rbx,
		Theme = require(Sim.Theme),
		tokens = require(Sim.Theme).base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slot = require(Sim.Slots).mgTutor,
		layer = layer,
		place = require(Sim.Tour).place,
		input = function()
			return Device.read().preferred
		end,
		aim = function(name: string)
			return if name == "TangleBar" then layer:FindFirstChild("TangleBar", true) else nil
		end,
		onFrame = function(fn: () -> ())
			return game:GetService("RunService").RenderStepped:Connect(fn)
		end,
		idle = env.idle,
	})
	remotes:WaitForChild("TutorialSync").OnClientEvent:Connect(function(state: any)
		overlay.render(if state.active == "tangle" then state.step else nil)
	end)
end
return TangleTutor
