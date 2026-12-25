-- Grow server: plots, the seed shop, planting, harvest, the sell stand, expansion and passes.
-- Server authority: clients send intents (a bed number, a seed id) checked by Validate; the
-- server owns stock, timers, rolls and coins. Restock Now is granted once per receipt.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Grow.Config)
local Analytics = require(Framework.Analytics)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Monetization = require(Framework.Monetization)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Grow.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Validate = require(Framework.Validate)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) }),
})
local economy = Economy.new(Config.currencies, function(player, currency, balance)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
end)
local analytics = Analytics.new()
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
	actions = {
		restock = function(_, data)
			return Rules.restock(Config, data, os.time(), true)
		end,
	},
})
local random = Random.new()
local function roll(): number
	return random:NextNumber()
end

local function perks(player: Player): (number, number)
	return Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
end

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "GrowRemotes", ReplicatedStorage
-- Server -> client: the player's own garden, shop and the current weather.
local sync = Instance.new("RemoteEvent")
sync.Name, sync.Parent = "GardenSync", remotes

local function push(player: Player, data: any)
	sync:FireClient(player, Rules.view(Config, data, (perks(player)), os.time()))
end

local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	event.OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(8, 4),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
				push(player, data)
			end
		end,
	}))
end

local seedIds = {}
for _, seed in Config.seeds do
	table.insert(seedIds, seed.id)
end
-- The most beds anyone can have: fully expanded with every pass.
local maxBed = Config.slots
	+ Config.expansion.slots * Config.expansion.max
	+ Rules.perks(Config, function()
		return true
	end)
local bedCheck = Validate.integer(1, maxBed)

remote("BuySeed", { Validate.oneOf(seedIds) }, function(player, data, id)
	Rules.buySeed(Config, economy, player, data, id, os.time())
end)
remote("Plant", { bedCheck, Validate.oneOf(seedIds) }, function(player, data, bed, id)
	local bonus, growth = perks(player)
	Rules.plant(Config, data, bed, id, os.time(), growth, bonus)
end)
remote("Harvest", { bedCheck }, function(player, data, bed)
	local weather = Rules.weather(Config, os.time())
	local crop = Rules.harvest(Config, data, bed, os.time(), roll, weather and weather.boost)
	if crop and crop.mutation then
		analytics.custom(player, "Mutation", 1)
	end
end)
remote("Expand", {}, function(player, data)
	Rules.expand(Config, economy, player, data)
end)

-- One plot per player in a row; standing on the plot's sell stand sells every crop.
local plots = table.create(Config.plots, false)
local plotOf: { [Player]: Part } = {}

local function buildPlot(player: Player, index: number)
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Size = `Plot{index}`, true, Vector3.new(80, 1, 80)
	floor.Position = Vector3.new((index - 1) * 100, 0, 0)
	floor:SetAttribute("Owner", player.UserId)
	local stand = Instance.new("Part")
	stand.Name, stand.Anchored, stand.Size = "SellStand", true, Vector3.new(8, 1, 8)
	stand.Position = floor.Position + Vector3.new(0, 1, -36)
	stand.Parent = floor
	stand.Touched:Connect(function(hit)
		local data = saves.get(player)
		if
			data
			and hit.Parent == player.Character
			and Rules.sell(Config, economy, player, data) > 0
		then
			push(player, data)
		end
	end)
	floor.Parent = workspace
	plotOf[player] = floor
	local function spawnOnPlot(character: Model)
		character:PivotTo(floor.CFrame + Vector3.new(0, 5, 0))
	end
	player.CharacterAdded:Connect(spawnOnPlot)
	if player.Character then
		spawnOnPlot(player.Character)
	end
end

-- Every few seconds: restock due shops and refresh each garden (growth and weather).
task.spawn(function()
	while true do
		task.wait(3)
		for player in plotOf do
			local data = saves.get(player)
			if data then
				Rules.restock(Config, data, os.time())
				push(player, data)
			end
		end
	end
end)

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
	buildPlot(player, index)
	push(player, data)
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
