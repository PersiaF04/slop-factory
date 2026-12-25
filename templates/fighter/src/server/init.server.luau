-- Fighter server: stat training, transformation and one shared PvE raid boss at a time.
-- Server authority: clients only name a stat to train or a technique to use (checked by
-- Validate); the server owns stats, timers, boss health and coins, and pays each fighter who
-- damaged a boss once when it falls (Raid.rewards).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Fighter.Config)
local Analytics = require(Framework.Analytics)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Monetization = require(Framework.Monetization)
local Raid = require(ReplicatedStorage.Fighter.Raid)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Fighter.Rules)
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
		transform = function(_, data)
			return Raid.force(Config, data, workspace:GetServerTimeNow())
		end,
	},
})

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "FighterRemotes", ReplicatedStorage
local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end
local sync, raidSync = remote("FighterSync"), remote("RaidSync") -- server -> client views

local raidIndex = 1
local raid = Raid.start(Config.raids[raidIndex])
local function syncRaid()
	raidSync:FireAllClients({ boss = raid.boss.id, name = raid.boss.name, health = raid.health })
end

local function guarded(
	name: string,
	checks: { any },
	burst: number,
	handler: (Player, any, ...any) -> ()
)
	remote(name).OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(burst, burst),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
				sync:FireClient(player, Rules.view(Config, data))
			end
		end,
	}))
end

guarded("Train", { Validate.oneOf(Config.stats) }, 4, function(player, data, stat)
	local now = workspace:GetServerTimeNow()
	local boost = Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
	Rules.train(Config, data, stat, now, boost * Raid.multiplier(Config, data, now))
end)

guarded("Transform", {}, 1, function(player, data)
	if Raid.transform(Config, data, workspace:GetServerTimeNow()) then
		analytics.custom(player, "Transformed")
	end
end)

local techniqueIds = {}
for _, technique in Config.techniques do
	table.insert(techniqueIds, technique.id)
end
guarded("Hit", { Validate.oneOf(techniqueIds) }, 4, function(player, data, id)
	if Raid.hit(Config, raid, data, player, id, workspace:GetServerTimeNow()) == 0 then
		return
	end
	syncRaid()
	if raid.health > 0 then
		return
	end
	-- Paid once per fighter; one who already left keeps nothing (the boss is server state).
	for _, owed in Raid.rewards(raid) do
		local owner = saves.get(owed.player)
		if owner then
			economy:apply(
				owed.player,
				owner,
				{ currency = Config.coins, amount = owed.amount, reason = "Raid" }
			)
		end
	end
	analytics.custom(player, `RaidCleared_{raid.boss.id}`)
	task.delay(10, function()
		raidIndex = raidIndex % #Config.raids + 1
		raid = Raid.start(Config.raids[raidIndex])
		syncRaid()
	end)
end)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if not data or not player.Parent then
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
	sync:FireClient(player, Rules.view(Config, data))
	syncRaid()
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	saves.release(player)
end)
