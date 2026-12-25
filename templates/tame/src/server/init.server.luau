-- Tame server: zones, wild spawns (server RNG), the taming meter, the Taming Lure product,
-- followers and bond.
-- The server times the meter itself (a client only says start and stop) and checks reach.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Tame.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local Economy = require(Framework.Economy)
local Leaderboards = require(Framework.Leaderboards)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Hooks = require(ReplicatedStorage.Tame.Hooks)
local LiveEvents = require(Framework.LiveEvents)
local LiveOps = require(Framework.LiveOps)
local MapKit = require(Framework.MapKit)
local Rules = require(ReplicatedStorage.Tame.Rules)
local Trade = require(ReplicatedStorage.Tame.Trade)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Trades = require(Framework.Trades)
local Validate = require(Framework.Validate)
local World = require(script.World)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Rules.defaults()
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#324)
			defaults.pendingTrades = {} -- Trades journal; finished on load (#583)
			return defaults
		end)(),
		migrations = Rules.migrations,
	}),
})
local analytics = Analytics.new()
-- First minute: start taming, finish a tame, set it following, then explore. The guarantee
-- is one free lure.
local onboarding = Onboarding.new({
	steps = {
		{ id = "StartTame", hint = "Walk up to a wild creature and start taming" },
		{ id = "Tame", hint = "Stop the meter in the zone to tame it" },
		{ id = "Follow", hint = "Set your new friend to follow you" },
	},
	nextGoal = "Tame a creature in the next zone",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			data.lures += 1
			player:SetAttribute("Lures", data.lures)
		end
	end,
})

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#342).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)
local rosterSync = Instance.new("RemoteEvent")
rosterSync.Name, rosterSync.Parent = "RosterSync", remotes -- server -> client copy, read-only
local function sync(player: Player, data: any)
	player:SetAttribute("Blessings", data.blessings) -- before the roster, for the HUD goals
	rosterSync:FireClient(player, data.roster)
end
local welcome = Instance.new("RemoteEvent")
welcome.Name, welcome.Parent = "WelcomeBack", remotes -- overnight bond, once per join
local result = Instance.new("RemoteEvent")
result.Name, result.Parent = "TameResult", remotes -- (outcome, creature id) to the tamer

-- Exactly-once lure grants through the framework's receipt handling.
-- Pure handlers from Rules; the server only shows the new lure count once one is granted.
local actions = Rules.actions(Config)
local lure = actions.lure
actions.lure = function(player, data, product)
	local granted = lure(player, data, product)
	if granted and player then
		player:SetAttribute("Lures", data.lures)
	end
	return granted
end
local passes = Monetization.start({
	saves = saves,
	economy = Economy.new({}),
	catalogue = Catalogue.new(Config.monetization, {}),
	actions = actions,
})

local function perks(player: Player): { slots: number, bonus: number }
	local slots, bonus = Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
	return { slots = slots, bonus = bonus }
end

-- A client intent: rate-limited and argument-checked before `handler` runs with live save data.
local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	event.OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(4, 2),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
			end
		end,
	}))
end

-- Live ops: the daily lure streak (ClaimStreak in, StreakSync out) pays into data.lures and
-- tells the claimer (DailyResult: lures paid, streak day); a running LiveConfig event fills
-- the `event` source, and any event boost makes spawns surge like the Glimmer Surge.
local dailyResult = Instance.new("RemoteEvent")
dailyResult.Name, dailyResult.Parent = "DailyResult", remotes
local multipliers: { [string]: { number } } = {}
local live = LiveOps.start({
	config = Hooks.liveops(Config.liveops),
	saves = saves,
	economy = {
		apply = function(self, player: Player, data: any, grant: any): (boolean, string?)
			local ok, reason = Hooks.WALLET.apply(self, player, data, grant)
			player:SetAttribute("Lures", data.lures)
			task.defer(function() -- once the claim has recorded the streak day
				dailyResult:FireClient(player, grant.amount, data.daily.streak)
			end)
			return ok, reason
		end,
	},
	multipliers = multipliers,
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)

-- Wild creatures: one Part each, named by a server id, with the creature's id and zone.
local rng = Random.new()
local wildFolder = Instance.new("Folder")
wildFolder.Name, wildFolder.Parent = "Wild", workspace
local wild: { [string]: { part: Part, creature: any, zone: string, index: number } } = {}
local nextWild = 0

local function spawnWild(zoneIndex: number)
	local zone = Config.zones[zoneIndex]
	local now = os.time()
	local surging = #LiveEvents.active(Hooks.surgeEvents(now), now) > 0
		or #(multipliers.event or {}) > 0
	local collection = Collectibles.new(Hooks.surgeSpec(Rules.zoneSpec(Config, zone.id), surging))
	local creature = Collectibles.roll(collection, function()
		return rng:NextNumber()
	end)
	nextWild += 1
	local id = `w{nextWild}`
	local origin = Rules.zoneOrigin(zoneIndex)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Size = id, true, Vector3.new(3, 3, 3)
	part.Position =
		Vector3.new(origin[1] + rng:NextInteger(-30, 30), 3, origin[3] + rng:NextInteger(-30, 30))
	part:SetAttribute("Creature", creature.id)
	part.Parent = wildFolder
	wild[id] = { part = part, creature = creature, zone = zone.id, index = zoneIndex }
end

-- The world from the spec (#736): the camp, one gated meadow per zone origin, the sky.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.UDim2, rbx.Enum = UDim2, Enum
World.build(Config, Rules, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)
for index, zone in Config.zones do
	for _ = 1, zone.wild do
		spawnWild(index)
	end
end

-- Server-measured distance from a player's character to a part (huge when not spawned).
local function distance(player: Player, part: BasePart): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root then ((root :: BasePart).Position - part.Position).Magnitude else math.huge
end

-- The meter starts on the server's clock when a player in reach starts taming.
local taming: { [Player]: { id: string, startedAt: number } } = {}

remote("StartTame", { Validate.string(12) }, function(player, data, id)
	local target = wild[id]
	if
		target
		and Rules.canEnter(Config, data, target.zone)
		and distance(player, target.part) <= Rules.REACH
	then
		taming[player] = { id = id, startedAt = os.clock() }
		onboarding.did(player, "StartTame")
	end
end)

remote("StopTame", {}, function(player, data)
	local attempt = taming[player]
	taming[player] = nil
	local target = attempt and wild[attempt.id]
	if not target then
		return
	end
	local elapsed = os.clock() - attempt.startedAt
	local uid, outcome =
		Rules.tame(Config, data, target.creature, elapsed, os.time(), perks(player))
	if uid then
		wild[attempt.id] = nil
		target.part:Destroy()
		spawnWild(target.index)
		moments.mark("tame", attempt.id, player)
		if target.creature.rarity ~= Config.collection.rarities[1].name then
			moments.mark("rare-pull", target.creature.id, player) -- a Rare or rarer creature bonded
		end
		analytics.custom(player, "Tamed", 1)
		analytics.onboarding(player, "FirstCollect")
		onboarding.rewarded(player)
		onboarding.did(player, "Tame")
	end
	player:SetAttribute("Lures", data.lures)
	result:FireClient(player, outcome, target.creature.id)
	sync(player, data)
end)

remote("Follow", { Validate.string(12), Validate.boolean() }, function(player, data, uid, on)
	if Rules.setFollowing(Config, data, uid, on) then
		if on then
			onboarding.did(player, "Follow")
		end
		sync(player, data)
	end
end)

-- Prestige: release a max-level creature for a permanent blessing and a lure.
remote("Release", { Validate.string(12) }, function(player, data, uid)
	local creature = data.roster[uid]
	if creature and Rules.release(Config, data, uid) then
		analytics.custom(player, "Released", data.blessings)
		player:SetAttribute("Lures", data.lures)
		result:FireClient(player, "released", creature.id)
		sync(player, data)
	end
end)

local zoneIds = {}
for _, zone in Config.zones do
	table.insert(zoneIds, zone.id)
end
remote("EnterZone", { Validate.oneOf(zoneIds) }, function(player, data, zoneId)
	local character = player.Character
	if character and Rules.canEnter(Config, data, zoneId) then
		local origin = Rules.zoneOrigin(table.find(zoneIds, zoneId) :: number)
		character:PivotTo(CFrame.new(origin[1], 5, origin[3]))
	end
end)

-- Trades: both players ask each other, offer up to Trade.SIZE non-following creatures,
-- then both confirm. The framework's Trades escrows offers and re-checks them on the swap.
local tradeInventory = Trade.inventory(Config, Collectibles.new(Config.collection))
local trades = Trades.new({
	inventory = tradeInventory,
	getData = function(player)
		local data = saves.get(player)
		return data and Trade.view(data, perks(player).slots)
	end,
	-- Trade journal (#583): the swap waits until both saves hold its record.
	persist = function(a, b)
		for _, player in { a, b } do
			saves.awaitSaved(player, function(saved)
				return next(saved.pendingTrades or {}) ~= nil
			end, 10)
		end
	end,
	maxValueRatio = Trade.MAX_VALUE_RATIO,
})
local asked: { [Player]: Player } = {}
local tradeOf: { [Player]: any } = {}
local tradeSync = Instance.new("RemoteEvent")
tradeSync.Name, tradeSync.Parent = "TradeSync", remotes -- each side's view, or nil when closed
local tradeAsked = Instance.new("RemoteEvent")
tradeAsked.Name, tradeAsked.Parent = "TradeAsked", remotes -- (asker's name) to the asked

local function syncTrade(trade: any, open: boolean)
	for index, player in trade.players do
		local other = trade.players[3 - index]
		local otherData = saves.get(other)
		local theirs = {}
		for _, uid in trade.offers[other] do
			local creature = otherData and otherData.roster[uid]
			table.insert(theirs, if creature then creature.id else "?")
		end
		tradeOf[player] = if open then trade else nil
		tradeSync:FireClient(
			player,
			if open
				then {
					with = other.DisplayName,
					mine = trade.offers[player],
					theirs = theirs,
					confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true },
				}
				else nil
		)
		local data = saves.get(player)
		if data then
			sync(player, data)
		end
	end
end

remote("TradeAsk", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local other = Players:GetPlayerByUserId(userId)
	if not (other and saves.get(other)) then
		return
	elseif Trade.ask(asked, player, other) then
		local trade = trades.open(player, other)
		if trade then
			syncTrade(trade, true)
		end
	elseif asked[player] == other then
		tradeAsked:FireClient(other, player.DisplayName) -- they tap Trade back to accept
	end
end)

remote("TradeOffer", { Trade.uidList }, function(player, _, uids)
	local trade = tradeOf[player]
	if trade and trades.offer(trade, player, uids) then
		syncTrade(trade, true)
	end
end)

remote("TradeConfirm", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		local _, outcome = trades.confirm(trade, player)
		local done = trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]]
		if done and not outcome then
			analytics.custom(player, "Traded", 1)
		end
		syncTrade(trade, not done)
	end
end)

remote("TradeCancel", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		trades.close(trade)
		syncTrade(trade, false)
	end
end)

-- Every second followers gain bond; the roster copy goes out every few seconds.
task.spawn(function()
	local second = 0
	while true do
		task.wait(1)
		second += 1
		for _, player in Players:GetPlayers() do
			onboarding.tick(player)
			onboarding.publish(player)
			local data = saves.get(player)
			if data then
				Rules.bondTick(Config, data, 1)
				data.lastSeen = os.time()
				if second % Rules.SYNC_EVERY == 0 then
					sync(player, data)
				end
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if data then
		Trades.recover(tradeInventory, Trade.view(data, 0)) -- a crash-cut trade finishes on load
	end
	if data and player.Parent then
		analytics.joined(player)
		onboarding.start(player, next(data.roster) ~= nil or data.lures > 0)
		local away = Hooks.offlineBond(Config, data, os.time())
		if away > 0 then
			analytics.custom(player, "OfflineBond", away)
			welcome:FireClient(player, away)
		end
		player:SetAttribute("Lures", data.lures)
		sync(player, data)
		live.push(player)
	end
end

-- Blessings leaderboard plus spec badges on marked moments (#324): the board serves the
-- client panel through the guarded LeaderboardRequest remote.
local board = Leaderboards.new(
	DataStoreService:GetOrderedDataStore(`{Config.name}_Blessings`),
	{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
)
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
end
Leaderboards.serve(remotes, { topBonds = board })
local badgeIds: { [string]: number } = {}
local badgeDefs: { any } = Config.badges or {}
for _, badge in badgeDefs do
	badgeIds[badge.id] = badge.badgeId or 0 -- publish fills the real badge id
end
local badges = Badges.new(badgeIds, {
	userHasBadge = function(userId, badgeId)
		return BadgeService:UserHasBadgeAsync(userId, badgeId)
	end,
	awardBadge = function(userId, badgeId)
		return BadgeService:AwardBadgeAsync(userId, badgeId)
	end,
})
local milestones = Milestones.start({
	config = Config,
	saves = saves,
	badges = badges,
	leaderboards = { topBonds = board },
})

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	onboarding.left(player)
	milestones.forget(player)
	badges.forget(player)
	taming[player] = nil
	asked[player] = nil
	local trade = tradeOf[player]
	if trade then
		trades.close(trade)
		syncTrade(trade, false)
	end
	saves.release(player)
end)
