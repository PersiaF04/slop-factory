--!strict
-- ReplicatedFirst loader for #1165: shows the paper-craft screen while the place streams,
-- preloads the critter/egg/kite meshes and textures with real progress, and hands the same
-- screen to TeleportService so dune/AFK hops never flash a bare baseplate. This script owns
-- the services and timers; the look lives in Loading.luau. Nothing here touches
-- init.client.luau (it sits at Luau's register ceiling, #1157).

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Loading = require(script:WaitForChild("Loading"))

local ASSET_FOLDERS = { "PetMeshes", "EggMeshes", "KiteMeshes", "StarfallMeshes" }
local reduced = GuiService.ReducedMotionEnabled
local done = false

pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local rbx = {
	Instance = Instance,
	UDim2 = UDim2,
	UDim = UDim,
	Vector2 = Vector2,
	Color3 = Color3,
	ColorSequence = ColorSequence,
	Enum = Enum,
}
local screen = Loading.build(
	rbx,
	script:GetAttribute("title") or game.Name,
	Loading.TIPS[1],
	script:GetAttribute("paperCloud")
)
local gui = screen.gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- The card grows with the screen (tablet, desktop, ultrawide) and follows a rotation or a
-- resized window; destroying the gui after the exit cuts this connection. Once the exit
-- starts it holds still, so a resize never snaps the shade back mid-wipe.
local function fitCard()
	if done then
		return
	end
	local size = gui.AbsoluteSize
	Loading.fit(rbx, screen, { X = size.X, Y = size.Y })
end
fitCard()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCard)

-- The same screen rides teleports to the dune and AFK places.
pcall(function()
	TeleportService:SetTeleportGui(gui)
end)

local shown = 0
local function setProgress(fraction: number, group: string?)
	shown = Loading.advance(shown, fraction)
	fraction = shown
	screen.status.Text = Loading.status(fraction, group)
	screen.fill.Size = UDim2.fromScale(fraction, 1)
	screen.kite.Position = UDim2.new(fraction, 0, 0.5, 0)
end
setProgress(0)

-- The hero kite and its string; under reduced motion they hold this first pose.
local Kite = Loading.Kite
local Exit = Loading.Exit
local function flyHero(t: number)
	local tilt, rise = Kite.bob(t)
	local at = { Kite.HERO[1], Kite.HERO[2] + rise }
	screen.kites.hero.Position = UDim2.fromScale(at[1], at[2])
	screen.kites.hero.Rotation = 45 + tilt
	Kite.lay(rbx, screen.kites.pieces, Kite.flutter(t, Kite.SEGMENTS, at), gui.AbsoluteSize)
end
flyHero(0)

-- Gentle kite bob, the hero kite and the drifting cloud bands — all skipped under
-- reduced motion. The screen's one RenderStepped connection, cut when it leaves; it also
-- times the frames, so Lite (a low-end device) is known by the exit.
local t, frames = 0, 0
local render: RBXScriptConnection? = nil
if not reduced then
	render = RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		frames += 1
		screen.kite.Rotation = 45 + math.sin(t * 3) * 4
		flyHero(t)
		for i, band in screen.clouds do
			local layer = Loading.Sky.LAYERS[i]
			band.Position = UDim2.fromScale(Loading.Sky.drift(layer.speed, t), layer.y)
		end
	end)
end

-- Lite, from the framework's Device once it has replicated; unknown reads as not Lite.
local function lowEnd(): boolean
	local ok, low = pcall(function()
		local framework = ReplicatedStorage:FindFirstChild("Framework")
		local Device = require(framework:FindFirstChild("device"):FindFirstChild("Device"))
		return Device.read(if t > 0 then frames / t else nil).lowEnd
	end)
	return ok and low == true
end

-- The camera eases down from high above into its resting place behind the player.
local function flyIn()
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not camera or not root then
		return
	end
	local rest = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local start = Loading.Fly.from({ Vector3 = Vector3 }, rest.Position, root.Position)
	camera.CFrame = CFrame.lookAt(start, root.Position)
	local info = TweenInfo.new(Loading.Fly.SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(camera, info, { CFrame = rest })
	tween.Completed:Once(function()
		camera.CameraType = Enum.CameraType.Custom
	end)
	tween:Play()
end

-- The plain cross-fade (reduced motion and Lite): no movement, every layer just goes clear.
local function fade()
	local info = TweenInfo.new(Loading.FADE_SECONDS)
	for _, d in gui:GetDescendants() do
		for _, prop in { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" } do
			pcall(function()
				TweenService:Create(d, info, { [prop] = 1 }):Play()
			end)
		end
	end
end

-- The torn-paper wipe: sky and card slide off to the left together, the shade teeth on
-- the sky's edge trailing, and the world shows through behind them.
local function wipe()
	local info = TweenInfo.new(Exit.WIPE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, tooth in screen.teeth do
		tooth.Visible = true
	end
	for _, part in gui:GetChildren() do
		if part:IsA("GuiObject") then
			local shift = UDim2.fromScale(-1.2, 0)
			TweenService:Create(part, info, { Position = part.Position + shift }):Play()
		end
	end
end

local function finish()
	if done then
		return
	end
	done = true
	if render then
		render:Disconnect()
	end
	local style = Exit.style(reduced, lowEnd())
	if style == "wipe" then
		wipe()
		flyIn()
	else
		fade()
	end
	task.delay(
		(if style == "wipe" then Exit.WIPE_SECONDS else Loading.FADE_SECONDS) + 0.05,
		function()
			gui:Destroy()
		end
	)
end

-- Phases: Skip while loading after its wait, Tap to play once ready (or at the cap), then
-- leave on a tap, a skip or Tap to play's own timeout. Preloading carries on after a skip.
local started = os.clock()
local readyAt: number? = nil
local tapped, skipped = false, false
screen.skip.Activated:Connect(function()
	skipped = true
end)
screen.play.Activated:Connect(function()
	tapped = true
end)
task.spawn(function()
	while not done do
		local elapsed = os.clock() - started
		local phase = Exit.phase({
			elapsed = elapsed,
			readyAt = readyAt,
			cap = Loading.CAP_SECONDS,
			tapped = tapped,
			skipped = skipped,
		})
		screen.skip.Visible = Exit.skipShown(elapsed, phase)
		screen.play.Visible = phase == "ready"
		if phase == "leave" then
			finish()
		end
		task.wait(0.1)
	end
end)

-- Rotating tips until the screen leaves, picked by time so a slow frame never skips one.
task.spawn(function()
	while not done do
		task.wait(Loading.TIP_SECONDS)
		if done then
			break
		end
		screen.tip.Text = Loading.TIPS[Loading.tipIndex(os.clock() - started, #Loading.TIPS)]
	end
end)

task.spawn(function()
	-- The place itself streams first; the cap still applies if this yields forever.
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	-- The instances carrying meshes, textures and sounds; a folder that never arrives
	-- just doesn't count.
	local roots = {}
	for _, name in ASSET_FOLDERS do
		local folder = ReplicatedStorage:WaitForChild(name, 4)
		if folder then
			table.insert(roots, folder)
		end
	end
	local targets = Loading.targets(roots)
	local hudArt = Loading.uiArt(rbx, tonumber(script:GetAttribute("paperPanel")))
	if hudArt then
		table.insert(targets, hudArt)
	end
	for i, target in targets do
		if not done then
			setProgress(Loading.progress(i - 1, #targets), target.group)
		end
		pcall(function()
			ContentProvider:PreloadAsync({ target.instance })
		end)
	end
	if not done then
		setProgress(1)
		readyAt = os.clock() - started
	end
end)
