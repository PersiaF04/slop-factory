--!strict
-- Kite Dive's client glue (#1167): builds DiveFeel, DiveRings, DiveFlare, DiveFlight, DiveCard
-- and DiveHud (on DivePaper) on the #1132 env (motion, fx, layers) and the live engine, so init.client only
-- calls this (it has no registers to spare, #1157). The modules it wires take everything injected and carry the
-- Lune specs; this file is the Roblox side of their deps and holds no rules of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type Host = {
	config: any,
	sfx: any, -- the client's Sfx player
	settings: () -> any, -- the player's Accessibility settings
}

local function each(signal: RBXScriptSignal): any
	return function(fn)
		local c = signal:Connect(fn)
		return function()
			c:Disconnect()
		end
	end
end

return function(env: any, host: Host)
	local Simulator, Framework =
		ReplicatedStorage:WaitForChild("Simulator"), ReplicatedStorage.Framework
	local Skydive, Tokens = require(Simulator.Skydive) :: any, require(Simulator.Theme) :: any
	local Sfx, Device = require(Framework.Sfx) :: any, require(Framework.device.Device) :: any
	local remotes, spec = ReplicatedStorage:WaitForChild("Remotes"), host.config.dive
	local rbx = table.clone(env.rbx)
	rbx.Vector3, rbx.Font, rbx.NumberSequence, rbx.NumberRange =
		Vector3, Font, NumberSequence, NumberRange
	local deps: any = {
		spec = spec,
		Skydive = Skydive,
		text = (require(Simulator.DiveScore) :: any).TEXT,
		rbx = rbx,
		motion = env.motion,
		fx = env.fx,
		cameraFx = env.camera,
		Theme = Tokens,
		theme = Tokens, -- the V3 dive modules (DiveBand) read d.theme
		tokens = Tokens.base,
		slots = require(Simulator.Slots),
		fit = (require(Framework.device.Fit) :: any).apply,
		layer = env.layers.get,
		world = workspace,
		Actions = require(Framework.device.Actions),
		cas = game:GetService("ContextActionService"),
		character = function()
			return game:GetService("Players").LocalPlayer.Character
		end,
		camera = function()
			return workspace.CurrentCamera
		end,
		onStep = each(RunService.PreSimulation),
		onFrame = each(RunService.PreRender),
		sound = function()
			return Sfx.enabled(host.settings())
		end,
		phone = function()
			return Device.read().smallScreen
		end,
		sync = remotes:WaitForChild("DiveSync"),
		flare = function()
			(remotes:WaitForChild("DiveFlare") :: RemoteEvent):FireServer()
		end,
		cue = host.sfx.play,
		abbreviate = (require(Simulator.Rules) :: any).abbreviate,
		currency = host.config.train.currency,
		delay = task.delay,
		top = Skydive.top(spec),
		Card = require(script.Parent.DiveCard),
		Paper = require(script.Parent.DivePaper),
		iconArt = require(script.Parent.IconArt), -- the glide medallion and its cooldown ring (#1199)
		icons = require(Simulator.Icons),
		Ring = require(script.Parent.ComboRing),
		ringRules = require(Simulator.ComboMeter),
		tweens = env.tweens,
	}
	local function make(name: string): any
		return (require(script.Parent:WaitForChild(name) :: ModuleScript) :: any).new(deps)
	end
	deps.feel, deps.rings, deps.button = make("DiveFeel"), make("DiveRings"), make("DiveFlare")
	deps.flight, deps.band = make("DiveFlight"), make("DiveBand")
	require(script.Parent.DiveTutor).mount(deps)
	return (require(script.Parent.DiveHud) :: any).start(deps)
end
