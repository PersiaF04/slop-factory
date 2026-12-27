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

local ASSET_FOLDERS = { "PetMeshes", "EggMeshes", "KiteMeshes" }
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
local screen = Loading.build(rbx, game.Name, Loading.TIPS[1])
local gui = screen.gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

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
-- reduced motion, in one RenderStepped loop.
if not reduced then
	task.spawn(function()
		local t = 0
		while not done and gui.Parent do
			t += RunService.RenderStepped:Wait()
			screen.kite.Rotation = 45 + math.sin(t * 3) * 4
			flyHero(t)
			for i, band in screen.clouds do
				local layer = Loading.Sky.LAYERS[i]
				band.Position = UDim2.fromScale(Loading.Sky.drift(layer.speed, t), layer.y)
			end
		end
	end)
end

-- The plain cross-fade (reduced motion): no movement, every layer just goes clear.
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
	local style = Exit.style(reduced)
	if style == "wipe" then
		wipe()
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
	local started = os.clock()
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
