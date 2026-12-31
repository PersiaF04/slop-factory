--!strict
-- The AFK place's UI kit (#1190): the AFK client returns before init.client builds env.motion
-- and env.fx, so this builds the island's own Motion gate (the device's Reduced Motion, and Lite
-- on a low-end phone) and FxPool (the same budget, flying on the island ScreenGui), and hands
-- ui/IslandChips the shared tokens and icons. Called once per join, never per frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sim = ReplicatedStorage:WaitForChild("Simulator")
local AfkUi = {}

function AfkUi.env(gui: ScreenGui): any
	local GuiService = game:GetService("GuiService")
	local RunService = game:GetService("RunService")
	local Device = require(ReplicatedStorage.Framework.device.Device)
	local Theme = require(Sim.Theme)
	local motion = require(script.Parent.ui.Motion).new({
		tweens = game:GetService("TweenService"),
		TweenInfo = TweenInfo,
		Enum = Enum,
		Instance = Instance,
		Spring = require(ReplicatedStorage.Framework.Spring),
		reducedMotion = function()
			return GuiService.ReducedMotionEnabled
		end,
		onStep = function(fn)
			local c = RunService.PreRender:Connect(fn)
			return function()
				c:Disconnect()
			end
		end,
	})
	local info = Device.read()
	motion.setLite(info.lowEnd)
	-- PlayerKites' juice (flutter, tail wave, rebirth sparkles) follows this gate too (#1569).
	require(script.Parent.KiteWorld).use(motion)
	local rbx = {
		Instance = Instance,
		UDim2 = UDim2,
		UDim = UDim,
		Vector2 = Vector2,
		Vector3 = Vector3,
		Color3 = Color3,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
		Enum = Enum,
		Font = Font,
	}
	return {
		rbx = rbx,
		theme = Theme,
		icons = require(Sim.Icons),
		clock = require(Sim.AfkChips).timer,
		abbreviate = require(Sim.Rules).abbreviate,
		motion = motion,
		fx = require(script.Parent.ui.FxPool).new({
			Instance = Instance,
			motion = motion,
			rbx = rbx,
			theme = Theme,
			billboards = gui.Parent,
			layer = function()
				return gui
			end,
			delay = task.delay,
			budget = require(script.Parent.WorldFx).live().budget, -- fewer burst particles at low levels
		}),
		phone = info.smallScreen,
	}
end

return AfkUi
