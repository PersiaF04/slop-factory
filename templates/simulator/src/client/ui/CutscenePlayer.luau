--!strict
-- CutscenePlayer (#1215): plays a shared/CutscenePath path on the camera, under #1216's
-- CutsceneBars (two ink letterbox bars, the caption, a 44 pt Skip), which is built once and reused.
-- The HUD, panels and FX layers hide and the character's controls pause while it plays. Skip
-- takes a tap or click, Enter or Backspace, or gamepad B. One render step after CameraFx runs
-- only while a path plays and is unbound at its end; it only samples the path, never waits.
-- Under reduced motion or Effects: Lite the same beats play as hard cuts (CutscenePath.reduced;
-- the intro's spline still glides, without its orbit) and the bars snap. Camera type, subject,
-- FOV, layers and controls come back after every path, skipped or not. Client-only: the server owns nothing here.
--
--   local cutscenes = require(script.ui.CutscenePlayer).new(env)
--   cutscenes.play(path, function(skipped) ... end) -- false when one is already playing
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Cutscene = require(ReplicatedStorage.Simulator.Cutscene)
local CutscenePath = require(ReplicatedStorage.Simulator.CutscenePath)
local Theme = require(ReplicatedStorage.Simulator.Theme)
local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Device = require(ReplicatedStorage.Framework.device.Device)
local CutsceneBars = require(script.Parent.CutsceneBars)

local CutscenePlayer = {}

CutscenePlayer.STEP = "SimulatorCutscenePath"
CutscenePlayer.ACTION = "CutscenePathSkip"
CutscenePlayer.FOV = 70 -- held while a path plays
CutscenePlayer.HIDE = table.freeze({ "HUD", "Panels", "FX" }) -- layers off while it plays
CutscenePlayer.SKIP = table.freeze({
	title = Cutscene.TEXT.skip,
	keyboard = { Enum.KeyCode.Return, Enum.KeyCode.Backspace },
	gamepad = { Enum.KeyCode.ButtonB },
	menu = true, -- the bars' Skip chip is the touch button
})

-- The character's controls (PlayerModule), or nil when a game ships without them.
local function controls(): any?
	local ok, found = pcall(function()
		local scripts = Players.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		return module and (require(module) :: any):GetControls()
	end)
	return if ok then found else nil
end

function CutscenePlayer.new(env: any)
	local motion, layers = env.motion, env.layers
	local transition, hud = layers.get("Transition"), layers.get("HUD")
	local bars = CutsceneBars.new({
		rbx = env.rbx,
		theme = Theme,
		text = Cutscene.TEXT,
		phone = Device.read().smallScreen,
	}, transition)
	local playing: any = nil

	local function finish(skipped: boolean)
		local p = playing
		if not p then
			return
		end
		playing = nil
		RunService:UnbindFromRenderStep(CutscenePlayer.STEP)
		Actions.unbind(ContextActionService, CutscenePlayer.ACTION)
		bars.set(0, nil)
		bars.show(false)
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType, camera.CameraSubject = p.cameraType, p.subject
			camera.FieldOfView = p.fov
		end
		for name, was in p.layers do
			local layer = layers.get(name)
			if layer:IsA("LayerCollector") then
				layer.Enabled = was
			else
				layer.Visible = was
			end
		end
		local c = controls()
		if c then
			c:Enable()
		end
		task.spawn(p.done, skipped)
	end

	local function step(dt: number)
		local p, camera = playing, workspace.CurrentCamera
		if not p or not camera then
			return
		end
		p.t += dt
		local pose = CutscenePath.sample(p.path, p.t)
		local e, l = pose.eye, pose.look
		camera.CFrame = CFrame.lookAt(Vector3.new(e.x, e.y, e.z), Vector3.new(l.x, l.y, l.z))
		local B = Cutscene.BARS
		local shut = CutscenePath.letterbox(p.path, p.t, B.ease, Cutscene.ease, p.reduced)
		local text = CutscenePath.text(pose)
		if shut ~= p.shut or text ~= p.text then -- only while the bars move or a beat changes
			p.shut, p.text = shut, text
			bars.set(B.size * shut, text)
		end
		if pose.done then
			finish(false)
		end
	end

	local self = {}
	function self.busy(): boolean
		return playing ~= nil
	end
	function self.play(path: CutscenePath.Path, done: (skipped: boolean) -> ()): boolean
		local camera = workspace.CurrentCamera
		if playing or not camera or not CutscenePath.validate(path) then
			return false
		elseif camera.CameraType == Enum.CameraType.Scriptable then
			return false -- another scene (a #1216 beat) has the camera: try again later
		end
		local reduced = not motion.enabled()
		local was = {}
		for _, name in CutscenePlayer.HIDE do
			local layer = layers.get(name) -- a ScreenGui, or a Frame under SimulatorHUD's Stage
			if layer:IsA("LayerCollector") then
				was[name], layer.Enabled = layer.Enabled, false
			else
				was[name], layer.Visible = layer.Visible, false
			end
		end
		playing = {
			path = if reduced then CutscenePath.reduced(path) else path,
			reduced = reduced,
			t = 0,
			done = done,
			cameraType = camera.CameraType,
			subject = camera.CameraSubject,
			fov = camera.FieldOfView,
			layers = was,
		}
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CutscenePlayer.FOV
		local c = controls()
		if c then
			c:Disable()
		end
		-- Skip stays clear of a landscape notch: the px the safe area stops short on the right.
		local edge = transition.AbsoluteSize.X - (hud.AbsolutePosition.X + hud.AbsoluteSize.X)
		bars.place(math.max(edge, 0))
		bars.set(0, nil)
		bars.show(true)
		RunService:BindToRenderStep(CutscenePlayer.STEP, Enum.RenderPriority.Camera.Value + 2, step)
		Actions.bind(
			ContextActionService,
			CutscenePlayer.ACTION,
			CutscenePlayer.SKIP,
			function(state)
				if state == Enum.UserInputState.Begin then
					finish(true)
				end
			end
		)
		return true
	end
	bars.skip.Activated:Connect(function()
		finish(true)
	end)
	motion.press(bars.skip)
	return self
end

return CutscenePlayer
