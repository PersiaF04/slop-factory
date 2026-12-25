-- Tycoon server: plots and build buttons. Server authority lives here: buttons are
-- server-side touches by the plot's owner, so no client sends a purchase.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Tycoon.Config)
local Analytics = require(Framework.Analytics)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Monetization = require(Framework.Monetization)
local Rules = require(ReplicatedStorage.Tycoon.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) }),
})

-- Balances replicate one way, through leaderstats values the client can read.
local economy = Economy.new(Config.currencies, function(player, currency, balance)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
end)

local analytics = Analytics.new()
-- Processes developer product receipts exactly once (Cash Crate) and answers pass ownership.
Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
})

local plots = table.create(Config.plots, false)
local plotOf: { [Player]: Model } = {}

local function part(
	parent: Instance,
	name: string,
	size: { number },
	at: { number },
	origin: Vector3
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size = name, true, Vector3.new(size[1], size[2], size[3])
	p.Position = origin + Vector3.new(at[1], at[2], at[3])
	p.Parent = parent
	return p
end

-- A server-side touch by the plot's owner runs `handler` with their live save data.
local function onOwnerTouch(pad: Part, owner: Player, handler: (any) -> ())
	pad.Touched:Connect(function(hit)
		local data = saves.get(owner)
		if data and hit.Parent == owner.Character then
			handler(data)
		end
	end)
end

-- Shows every built button's piece and every buyable button's pad; rebuilt after each change.
local function render(player: Player, data: any)
	local model = plotOf[player]
	local origin = model:GetPivot().Position
	model.Buttons:ClearAllChildren()
	for index, button in Config.buttons do
		local _, pad, build = Rules.slot(index)
		if data.built[button.id] then
			part(model.Buttons, button.id, { 8, 6, 8 }, build, origin)
		elseif Rules.available(Config, data, button.id) then
			local p = part(model.Buttons, `Buy {button.id}`, { 6, 1, 6 }, pad, origin)
			p:SetAttribute("Label", `{button.name}: {button.cost}`)
			onOwnerTouch(p, player, function(live)
				if Rules.buy(Config, economy, player, live, button.id) then
					render(player, live)
				end
			end)
		end
	end
end

local function buildPlot(player: Player, index: number, data: any)
	local origin = Rules.plotOrigin(index)
	local model = Instance.new("Model")
	model.Name = `Plot{index}`
	local floor =
		part(model, "Floor", { Rules.PLOT_SIZE, 1, Rules.PLOT_SIZE }, origin, Vector3.zero)
	model.PrimaryPart = floor
	local buttons = Instance.new("Folder")
	buttons.Name, buttons.Parent = "Buttons", model
	model.Parent = workspace
	plotOf[player] = model
	render(player, data)
	local function spawnOnPlot(character: Model)
		character:PivotTo(floor.CFrame + Vector3.new(0, 5, 0))
	end
	player.CharacterAdded:Connect(spawnOnPlot)
	if player.Character then
		spawnOnPlot(player.Character)
	end
end

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if not data or not player.Parent then
		return
	end
	local index = Rules.claim(plots, player)
	if not index then
		player:Kick("No free plot on this server, please rejoin.")
		return
	end
	analytics.joined(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name, value.Value, value.Parent = currency, economy:balance(data, currency), stats
	end
	stats.Parent = player
	buildPlot(player, index, data)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	Rules.release(plots, player)
	if plotOf[player] then
		plotOf[player]:Destroy()
		plotOf[player] = nil
	end
	saves.release(player)
end)
