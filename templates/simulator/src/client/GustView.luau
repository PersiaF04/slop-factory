-- Gust Riding (#852, spec train.gust): Train is hold-to-pull the kite string. A press sends
-- PullStart and a release PullRelease; the server judges the timing on its own clock. While a
-- gust is in its Perfect window the button says so (Gust.cue, display only). Touch holds the
-- button; E and ButtonL2 hold the pull on keyboard and pad.
-- Moved out of init.client.luau (#1756 split): init mounts it with env once Train exists.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Framework.device.Actions)
local Config = require(ReplicatedStorage.Simulator.Config)
local Device = require(ReplicatedStorage.Framework.device.Device)
local Feedback = require(ReplicatedStorage.Framework.Feedback)
local Gust = require(ReplicatedStorage.Simulator.Gust)
local Rules = require(ReplicatedStorage.Simulator.Rules)

local GustView = {}

function GustView.mount(env: any)
	if not Config.train.gust then
		return
	end
	local remotes, player, trainButton = env.remotes, env.player, env.trainButton
	local start, release = remotes:WaitForChild("PullStart"), remotes:WaitForChild("PullRelease")
	local pulling = false
	local function pull(down: boolean)
		if down ~= pulling then
			pulling = down
			if down then
				(start :: RemoteEvent):FireServer()
			else
				(release :: RemoteEvent):FireServer()
				if env.comboMeter then -- a pull is a hands-on Train tap too (#1203)
					env.comboMeter.tapped()
				end
			end
		end
	end
	trainButton.MouseButton1Down:Connect(function()
		pull(true)
	end)
	trainButton.MouseButton1Up:Connect(function()
		pull(false)
	end)
	trainButton.MouseLeave:Connect(function() -- a thumb sliding off lets go
		pull(false)
	end)
	Actions.bind(ContextActionService, "GustPull", {
		title = Rules.PULL_TEXT.hold,
		keyboard = { Enum.KeyCode.E },
		gamepad = { Enum.KeyCode.ButtonL2 },
		menu = true, -- the Train button is the touch target
	}, function(state)
		pull(state == Enum.UserInputState.Begin)
	end)
	task.spawn(function()
		while true do
			local seed = workspace:GetAttribute("GustSeed")
			if seed then
				local cue = Gust.cue(workspace:GetServerTimeNow(), seed)
				trainButton.Text = if cue.perfect
					then Rules.PULL_TEXT.release
					else Rules.PULL_TEXT.hold
			end
			task.wait(0.05)
		end
	end)
	-- Gust ribbons (#852 lane B): each gust is a streak of wind sweeping across the sky above the
	-- player, right overhead as it passes (Gust.ribbon), so the Perfect moment shows on the sky.
	-- Drawn locally each frame, never sent; it drops out while the frame rate is low-end.
	local ribbon = Instance.new("Part")
	ribbon.Name, ribbon.Anchored, ribbon.CanCollide, ribbon.CanQuery =
		"GustRibbon", true, false, false
	ribbon.Color, ribbon.CastShadow, ribbon.Material, ribbon.Size =
		Color3.new(1, 1, 1), false, Enum.Material.Neon, Vector3.new(0.4, 0.4, 36)
	local fps = 60
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		fps = Device.smoothFps(fps, dt)
		local seed, camera = workspace:GetAttribute("GustSeed"), workspace.CurrentCamera
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local phase = if seed and not Device.read(fps).lowEnd
			then Gust.ribbon(workspace:GetServerTimeNow(), seed)
			else nil
		if phase and root and camera then
			local right = camera.CFrame.RightVector
			local at = (root :: BasePart).Position + Vector3.new(0, 16, 0) + right * phase * 60
			ribbon.CFrame = CFrame.lookAt(at, at + right)
			ribbon.Transparency = 0.15 + 0.85 * phase * phase -- fades in, brightest overhead, out
			ribbon.Parent = workspace
		else
			ribbon.Parent = nil
		end
	end)
end

-- Gust Riding's Perfect burst (#852 lane B): each Perfect Pull in a row raises the server's
-- GustCombo (a miss drops it to 0), so every rise is a burst on Train and a short notice.
function GustView.burst(env: any)
	local player, note, trainButton, gui, make =
		env.player, env.note, env.trainButton, env.gui, env.make
	local HUE, motion = env.hue, env.motion
	local perfects = player:GetAttribute("GustCombo") or 0
	player:GetAttributeChangedSignal("GustCombo"):Connect(function()
		local combo = player:GetAttribute("GustCombo") or 0
		if combo > perfects then
			local burst = Gust.burst(combo)
			note("perfect", string.format(Rules.PULL_TEXT.perfect, burst.mult), HUE.train, 1.5)
			local opts = {
				target = trainButton,
				settings = env.settings(),
				pitch = burst.pitch,
				quiet = true,
			}
			Feedback.play(gui, "Perfect", burst.kind, opts)
			-- The screen-edge wind burst: a white rim that widens as the streak climbs, then fades.
			local edge = Gust.edge(combo, not motion.enabled())
			local camera = workspace.CurrentCamera
			if edge and camera then
				local view = camera.ViewportSize
				local rim = make("Frame", {
					Name = "WindBurst",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 20,
				}, gui.Parent) -- the screen's edge, not the Stage box's
				local stroke = make("UIStroke", {
					Color = Color3.new(1, 1, 1),
					Thickness = edge.width * math.min(view.X, view.Y),
					Transparency = 0.2,
				}, rim)
				local fade = TweenInfo.new(edge.seconds)
				game:GetService("TweenService"):Create(stroke, fade, { Transparency = 1 }):Play()
				task.delay(edge.seconds, rim.Destroy, rim)
			end
		end
		perfects = combo
	end)
end

return GustView
