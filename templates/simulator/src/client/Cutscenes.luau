--!strict
-- Cutscenes (#1216): plays the Cutscene beats the server sends (Cinema holds the player still
-- meanwhile): the camera flies the keys from its anchor under CutsceneBars, the HUD hides, the
-- controls stop, Skip (Return / ButtonB) ends it, and reduced motion holds one still frame. An
-- early end reports CutsceneDone. One render step only while a beat plays.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cutscenes = {}
Cutscenes.NAME = "SimulatorCutscene"
Cutscenes.KEEP = "SovereignFortress" -- the keep beat's model, dropped locally into place

export type Deps = {
	remotes: Instance,
	reduced: (() -> boolean)?, -- the Motion gate; GuiService.ReducedMotionEnabled when absent
	layer: ScreenGui?, -- full-bleed, on top (Layers' Transition); made here when absent
	hide: { ScreenGui }?, -- the HUD and panels, hidden while a beat plays
	safe: ScreenGui?, -- a CoreUISafeInsets gui (the HUD): Skip stays clear of a notch
	camera: any?, -- client/ui/CameraFx, for the beat's cues
	fx: any?, -- client/ui/FxPool, for the rebirth glow's Highlight
}

function Cutscenes.mount(deps: Deps)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Cutscene, Theme = require(Sim.Cutscene) :: any, require(Sim.Theme) :: any
	local Actions = require(Framework.device.Actions) :: any
	local done = deps.remotes:WaitForChild("CutsceneDone") :: RemoteEvent
	local reducedMotion: () -> boolean = deps.reduced
		or function()
			return game:GetService("GuiService").ReducedMotionEnabled
		end
	local layer = deps.layer
	if not layer then -- the dune place has no Layers: a full-bleed gui of its own, on top
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = Cutscenes.NAME, false, 40
		gui.ScreenInsets = Enum.ScreenInsets.None
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		layer = gui
	end
	local rbx = { Instance = Instance, UDim = UDim, UDim2 = UDim2, Vector2 = Vector2 }
	rbx.Color3, rbx.Font, rbx.Enum = Color3, Font, Enum
	local phone = (require(Framework.device.Device) :: any).read().smallScreen
	local bars = require(script.Parent.ui.CutsceneBars).new(
		{ rbx = rbx, theme = Theme, text = Cutscene.TEXT, phone = phone },
		layer
	)
	local playing: any = nil
	local function finish(skipped: boolean)
		local p = playing
		if not p then
			return
		end
		playing = nil
		RunService:UnbindFromRenderStep(Cutscenes.NAME)
		Actions.unbind(ContextActionService, "CutsceneSkip")
		for _, link in p.links do
			link:Disconnect()
		end
		if p.keep and p.home then
			p.keep:PivotTo(p.home) -- back where the server has it
		end
		if p.glow and deps.fx then
			deps.fx.release(p.glow)
		end
		bars.show(false)
		for gui, was in p.shown do
			(gui :: any)[if gui:IsA("LayerCollector") then "Enabled" else "Visible"] = was
		end
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		pcall(function() -- the default PlayerModule's controls back on
			p.controls:Enable()
		end)
		-- The server frees the player itself at the beat's full length; report only an early end.
		if skipped or p.length < Cutscene.length(p.beat) then
			done:FireServer(skipped)
		end
	end

	local function step()
		local p = playing
		local t = os.clock() - p.from
		if t >= p.length then
			return finish(false)
		end
		local eye, look = Cutscene.sample(p.beat, t, p.reduced)
		local a = p.anchor
		workspace.CurrentCamera.CFrame = CFrame.lookAt(
			a + Vector3.new(eye.x, eye.y, eye.z),
			a + Vector3.new(look.x, look.y, look.z)
		)
		local size = Cutscene.BARS.size * Cutscene.bars(p.beat, t, p.reduced)
		bars.set(size, Cutscene.caption(p.beat, t, p.reduced))
		if p.keep and p.home and not p.landed then
			local drop = Cutscene.drop(p.beat, t, p.reduced)
			p.keep:PivotTo(p.home + Vector3.new(0, drop, 0))
			p.landed = drop <= 0
		end
		for _, cue in p.beat.cues or {} do
			if deps.camera and cue.at > p.last and cue.at <= t then -- CameraFx skips a 0
				deps.camera.shake(cue.shake or 0)
				deps.camera.punch(cue.punch or 0)
			end
		end
		p.last = t
	end

	local function skipped()
		finish(true)
	end
	local function keep(p: any, model: Instance?)
		if model and model:IsA("Model") and not p.keep then
			p.keep, p.home = model, model:GetPivot()
		end
	end

	local function play(id: any, anchor: any, length: any)
		local beat = Cutscene.beat(id)
		if playing or not beat or typeof(anchor) ~= "Vector3" or type(length) ~= "number" then
			return
		end
		local reduced = reducedMotion()
		local p: any = { beat = beat, anchor = anchor, from = os.clock(), last = 0 }
		p.shown, p.links = {}, { bars.skip.Activated:Connect(skipped) }
		p.reduced, p.length = reduced, math.min(Cutscene.length(beat, reduced), length)
		playing = p
		for _, gui in (deps.hide or {}) :: { Instance } do
			-- A layer or a Frame (the HUD's scaled Stage since 12-27): Enabled or Visible.
			local key = if gui:IsA("LayerCollector") then "Enabled" else "Visible"
			p.shown[gui] = (gui :: any)[key];
			(gui :: any)[key] = false
		end
		Actions.bind(ContextActionService, "CutsceneSkip", {
			title = Cutscene.TEXT.skip,
			keyboard = { Enum.KeyCode.Return },
			gamepad = { Enum.KeyCode.ButtonB },
			menu = true, -- the Skip button is the touch target
		}, function(state)
			if state == Enum.UserInputState.Begin then
				skipped()
			end
		end)
		local character = Players.LocalPlayer.Character
		p.glow = beat.glow and character and deps.fx and deps.fx.lease("highlight")
		if p.glow then -- the rebirth's light, on a pooled Highlight
			p.glow.FillColor, p.glow.OutlineColor =
				Color3.fromHex(Theme.base.premium), Color3.fromHex(Theme.base.chalk)
			p.glow.FillTransparency, p.glow.Adornee, p.glow.Parent = 0.55, character, character
		end
		if beat.drop then -- the keep may replicate a moment after the beat arrives
			keep(p, CollectionService:GetTagged(Cutscenes.KEEP)[1])
			local added = CollectionService:GetInstanceAddedSignal(Cutscenes.KEEP)
			p.links[2] = added:Connect(function(m)
				keep(p, m)
			end)
		end
		pcall(function()
			local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
			p.controls = (require(scripts:FindFirstChild("PlayerModule")) :: any):GetControls()
			p.controls:Disable()
		end)
		local safe, right = deps.safe, 0
		if safe then -- the notch's width at the right edge, from the safe gui's own rect
			right = (layer :: ScreenGui).AbsoluteSize.X
				- safe.AbsolutePosition.X
				- safe.AbsoluteSize.X
		end
		bars.place(right)
		bars.show(true)
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
		RunService:BindToRenderStep(Cutscenes.NAME, Enum.RenderPriority.Camera.Value, step)
	end
	(deps.remotes:WaitForChild("Cutscene") :: RemoteEvent).OnClientEvent:Connect(play)
	-- A respawn mid-beat replaces the character the controls and glow were on: just end it.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		finish(false)
	end)
end

return Cutscenes
