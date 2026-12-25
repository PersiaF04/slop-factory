-- Tower defence client: mobile-first HUD and a local view of the server's match. Draws the
-- path, build spots and enemies from MatchSync snapshots; taps send intents only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Defense.Config)
local Rules = require(ReplicatedStorage.Defense.Rules)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local me = tostring(player.UserId)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "DefenseUI", false

local function make(className: string, props: { [string]: any }, parent: Instance): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function button(text: string, position: UDim2, onClick: () -> ()): TextButton
	local b = make("TextButton", {
		Text = text,
		Position = position,
		Size = UDim2.fromScale(0.22, 0.09),
		AnchorPoint = Vector2.new(0.5, 1),
		TextScaled = true,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0.2, 0) }, b)
	make("UISizeConstraint", { MinSize = Vector2.new(56, 44) }, b) -- touch-target minimum
	b.Activated:Connect(onClick)
	return b
end

local status = make("TextLabel", {
	Size = UDim2.fromScale(0.6, 0.07),
	Position = UDim2.fromScale(0.5, 0.02),
	AnchorPoint = Vector2.new(0.5, 0),
	TextScaled = true,
	BackgroundTransparency = 0.4,
	Text = "Pick a difficulty",
}, gui)

-- The map, drawn locally from the config (visual only): path posts and tappable build spots.
local world = make("Folder", { Name = "DefenseMap" }, workspace)
for i = 1, Rules.pathLength(Config.map.path), 4 do
	local x, z = Rules.pointAt(Config.map.path, i)
	make(
		"Part",
		{
			Anchored = true,
			CanCollide = false,
			Size = Vector3.new(3, 0.2, 3),
			Position = Vector3.new(x, 0, z),
		},
		world
	)
end

local snapshot: any = { wave = 0, lives = 0, cash = {}, towers = {}, enemies = {} }
local selected = 1 -- index into the unit list
local units = Config.collection.collectibles
local function act(spot: number)
	local action = Rules.spotAction(Config, snapshot, me, spot, units[selected].id)
	if action.kind == "place" then
		remotes.Place:FireServer(units[selected].id, spot)
	elseif action.kind == "upgrade" then
		remotes.Upgrade:FireServer(action.uid)
	end
end
local spotLabels = {}
for spot, position in Config.map.spots do
	local pad = make(
		"Part",
		{
			Anchored = true,
			Size = Vector3.new(6, 1, 6),
			Position = Vector3.new(position[1], 0.5, position[2]),
		},
		world
	)
	make("ClickDetector", {}, pad).MouseClick:Connect(function()
		act(spot)
	end)
	local billboard = make(
		"BillboardGui",
		{ Size = UDim2.fromOffset(160, 44), StudsOffset = Vector3.new(0, 4, 0) },
		pad
	)
	spotLabels[spot] =
		make("TextLabel", { Size = UDim2.fromScale(1, 1), TextScaled = true }, billboard)
end

-- Enemies as plain parts moved to their server-reported progress along the path.
local enemyParts: { [string]: Part } = {}
remotes.MatchSync.OnClientEvent:Connect(function(next)
	snapshot = next
	status.Text = Rules.status(snapshot, me)
	for spot in Config.map.spots do
		spotLabels[spot].Text =
			Rules.spotAction(Config, snapshot, me, spot, units[selected].id).label
	end
	for uid, part in enemyParts do
		if not snapshot.enemies[uid] or snapshot.result then
			part:Destroy()
			enemyParts[uid] = nil
		end
	end
	for uid, enemy in snapshot.enemies do
		local part = enemyParts[uid]
			or make(
				"Part",
				{ Anchored = true, CanCollide = false, Size = Vector3.new(2, 2, 2) },
				world
			)
		enemyParts[uid] = part
		local x, z = Rules.pointAt(Config.map.path, enemy.progress)
		part.Position = Vector3.new(x, 1.5, z)
		part.Transparency = 0.6 * (1 - enemy.health / enemy.maxHealth)
	end
end)

-- Thumb-zone actions: difficulties to start a match, next wave, and which unit to place.
for i, difficulty in Config.difficulties do
	button(difficulty.name, UDim2.fromScale(0.14 + (i - 1) * 0.24, 0.86), function()
		remotes.StartMatch:FireServer(difficulty.id)
	end)
end
button("Next wave", UDim2.fromScale(0.26, 0.97), function()
	remotes.StartWave:FireServer()
end)
local unitButton
unitButton = button(units[selected].name, UDim2.fromScale(0.74, 0.97), function()
	selected = selected % #units + 1
	unitButton.Text = units[selected].name
end)

gui.Parent = player:WaitForChild("PlayerGui")
