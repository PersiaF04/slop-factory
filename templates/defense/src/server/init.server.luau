-- Tower defence server: saves, the economy and one co-op match per server. The match runs in
-- Sim on the server; clients send intents through guarded remotes and only display state.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Defense.Config)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Meta = require(ReplicatedStorage.Defense.Meta)
local Monetization = require(Framework.Monetization)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Defense.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Sim = require(ReplicatedStorage.Defense.Sim)
local Validate = require(Framework.Validate)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({ version = Config.saveVersion, defaults = Meta.defaults(Config) }),
})
local economy = Economy.new(Config.currencies, function(player, currency, balance)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
end)
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
})
local function owns(player: Player)
	return function(passId: number): boolean
		return passes.owns(player, passId)
	end
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local function event(name: string): RemoteEvent
	local remoteEvent = Instance.new("RemoteEvent")
	remoteEvent.Name, remoteEvent.Parent = name, remotes
	return remoteEvent
end
local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	event(name).OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(5, 4),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
			end
		end,
	}))
end

local matchSync = event("MatchSync")

local match: any = nil
local speed = 1
local difficultyIds = Rules.ids(Config.difficulties)
local unitIds = Rules.ids(Config.collection.collectibles)

remote("StartMatch", { Validate.oneOf(difficultyIds) }, function(_, _, difficultyId)
	if match then
		return
	end
	local players = {}
	for _, player in Players:GetPlayers() do
		if saves.get(player) and #players < Config.match.players then
			table.insert(players, player)
		end
	end
	speed = 1
	for _, player in players do
		speed = math.max(speed, Meta.matchSpeed(Config, owns(player))) -- lookups yield: before the match exists
	end
	match = Sim.new(Config, difficultyId, players)
end)

remote("StartWave", {}, function()
	if match then
		Sim.startWave(Config, match)
	end
end)

remote(
	"Place",
	{ Validate.oneOf(unitIds), Validate.integer(1, #Config.map.spots) },
	function(player, data, unitId, spot)
		if match then
			Rules.place(Config, match, player, data.loadout, unitId, spot)
		end
	end
)

remote("Upgrade", { Validate.string(16) }, function(player, _, uid)
	if match then
		Rules.upgrade(Config, match, player, uid)
	end
end)

remote(
	"SetMode",
	{ Validate.string(16), Validate.oneOf(Rules.MODES) },
	function(player, _, uid, mode)
		if match then
			Rules.setMode(match, player, uid, mode)
		end
	end
)

local function userId(player: Player): string
	return tostring(player.UserId)
end

-- Runs the match on the server; clients get a snapshot five times a second. When the match
-- ends, every player in it is paid its Coins once and the match is cleared.
local sinceSync = 0
RunService.Heartbeat:Connect(function(dt)
	if not match then
		return
	end
	Sim.step(Config, match, dt * speed, function(owner, unitId)
		local data = saves.get(owner)
		return if data then Meta.damageBonus(Config, data, unitId) else 0
	end)
	sinceSync += dt
	if sinceSync >= 0.2 or match.result then
		sinceSync = 0
		matchSync:FireAllClients(Sim.snapshot(match, userId))
	end
	if match.result then
		local coins = Meta.reward(Config, match)
		for _, player in match.players do
			local data = saves.get(player)
			if data then
				economy:apply(
					player,
					data,
					{ currency = Config.rewards.currency, amount = coins, reason = "Gameplay" }
				)
			end
		end
		match = nil
	end
end)

Players.PlayerAdded:Connect(function(player)
	local data = saves.load(player)
	if not data then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name, value.Value = currency, economy:balance(data, currency)
		value.Parent = stats
	end
	stats.Parent = player
end)

Players.PlayerRemoving:Connect(function(player)
	saves.release(player)
end)
