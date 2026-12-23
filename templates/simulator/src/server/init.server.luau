-- Simulator server: wires the framework to this game's Config. Server authority lives here;
-- clients only send intents through guarded remotes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Simulator.Config)
local Analytics = require(Framework.Analytics)
local Collectibles = require(Framework.Collectibles)
local Economy = require(Framework.Economy)
local Inventory = require(Framework.Inventory)
local Multipliers = require(Framework.Multipliers)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Simulator.Rules)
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
local inventory = Inventory.new({
	collection = Collectibles.new(Config.collection),
	capacity = Config.inventory.capacity,
	slots = Config.inventory.slots,
})
local zoneOf: { [Player]: string } = {}

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- A client intent: rate-limited and argument-checked before `handler` runs with live save data.
local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	event.OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(5, 1 / Config.train.cooldown),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
			end
		end,
		onReject = function(player)
			analytics.custom(player, "RemoteRejected", 1)
		end,
	}))
end

local function passBonus(_player: Player): number
	return 0 -- game passes arrive with monetization wiring
end

local function train(player: Player, data: any)
	local stack = Rules.stack(Config, data, inventory:bonuses(data), passBonus(player))
	local gain =
		Rules.trainGain(Config, zoneOf[player] or Config.zones[1].id, Multipliers.total(stack))
	economy:apply(
		player,
		data,
		{ currency = Config.train.currency, amount = gain, reason = "Gameplay" }
	)
	analytics.onboarding(player, "FirstCollect")
end

remote("Train", {}, train)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if not data then
		return
	end
	analytics.joined(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name = currency
		value.Value = economy:balance(data, currency)
		value.Parent = stats
	end
	stats.Parent = player
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	zoneOf[player] = nil
	saves.release(player)
end)
