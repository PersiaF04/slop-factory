-- Fighter server: stat training, transformation and one shared PvE raid boss at a time.
-- Server authority: clients only name a stat to train or a technique to use (checked by
-- Validate); the server owns stats, timers, boss health and coins, and pays each fighter who
-- damaged a boss once when it falls (Raid.rewards).
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Fighter.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local Catalogue = require(Framework.Catalogue)
local LiveOps = require(Framework.LiveOps)
local Duel = require(ReplicatedStorage.Fighter.Duel)
local Economy = require(Framework.Economy)
local Leaderboards = require(Framework.Leaderboards)
local MapKit = require(Framework.MapKit)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Onboarding = require(Framework.Onboarding)
local Raid = require(ReplicatedStorage.Fighter.Raid)
Raid.use(require(Framework.Transform))
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Fighter.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Validate = require(Framework.Validate)
local World = require(script.World)

-- The world from the spec (#730): the dojo courtyard, the raid arena, the duel ring and sky.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.UDim2, rbx.Enum = UDim2, Enum
World.build(Config, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Rules.defaults(Config)
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#327)
			return defaults
		end)(),
	}),
})
local economy = Economy.new(Config.currencies, function(player, currency, balance)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
end)
local analytics = Analytics.new()
-- First minute: train a stat, hit the raid boss, then clear it. The guarantee comes at 20 s and
-- pays for the first gear, so a new player's first upgrade lands inside 30 s (#686).
local onboarding = Onboarding.new({
	rewardSeconds = 20,
	steps = {
		{ id = "Train", hint = `Tap {Config.stats[1]} to train it` },
		{ id = "Hit", hint = "Hit the raid boss with a technique" },
	},
	nextGoal = `Help clear {Config.raids[1].name} for {Config.coins}`,
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			local amount = Config.gear[1].cost
			economy:apply(
				player,
				data,
				{ currency = Config.coins, amount = amount, reason = "Gameplay" }
			)
		end
	end,
})
-- Pure handlers from Raid; the server only adds the promo moment once a transform applies.
local actions = Raid.actions(Config, function()
	return workspace:GetServerTimeNow()
end)
local transform = actions.transform
actions.transform = function(player, data, product)
	local ok = transform(player, data, product)
	if ok then
		moments.mark("transform", data.transform.tier, player)
	end
	return ok
end
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
	actions = actions,
})

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "FighterRemotes", ReplicatedStorage

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#342).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)
local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end
local sync, raidSync = remote("FighterSync"), remote("RaidSync") -- server -> client views

-- Live ops (#337): the daily streak pays Coins on a ClaimStreak tap (StreakSync out) and
-- LiveConfig events show on the panel; the timed training event stays a local rule.
local live = LiveOps.start({
	config = Config.liveops,
	saves = saves,
	economy = economy,
	multipliers = {},
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)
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

-- Transformation tiers earned by a rank or raid boss milestone (or the total) are saved once.
local function earned(player: Player, data: any, milestone: string)
	local tiers = Raid.forms(Config).tiers
	for _, id in Raid.earn(Config, data, milestone) do
		for index, tier in tiers do
			if tier.id == id then
				analytics.custom(player, "TierUnlocked", index)
			end
		end
	end
end

guarded("Train", { Validate.oneOf(Config.stats) }, 4, function(player, data, stat)
	local now = workspace:GetServerTimeNow()
	local boost = Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
	local multiplier = boost
		* Raid.multiplier(Config, data, now)
		* Rules.gearMultiplier(Config, data)
		* (1 + Rules.event(Config, os.time()))
		* Rules.ascendMultiplier(Config, data)
	local before = Rules.rank(Config, Rules.total(Config, data)).id
	if Rules.train(Config, data, stat, now, multiplier) then
		onboarding.did(player, "Train")
		local rank = Rules.rank(Config, Rules.total(Config, data)).id
		if rank ~= before then
			moments.mark("milestone", rank, player) -- a rank-up
		end
		earned(player, data, rank)
	end
end)

local gearIds = {}
for _, piece in Config.gear do
	table.insert(gearIds, piece.id)
end
-- The intent names the piece it means, so a repeated tap cannot buy the one after.
guarded("BuyGear", { Validate.oneOf(gearIds) }, 2, function(player, data, id)
	if Rules.buyGear(Config, economy, player, data, id) then
		analytics.onboarding(player, "FirstUpgrade")
		local cost = Config.gear[data.gear].cost
		analytics.economy(
			player,
			"Sink",
			Config.coins,
			cost,
			economy:balance(data, Config.coins),
			"Shop",
			id
		)
	end
end)

-- Ascension: the intent takes no arguments; Rules.ascend checks the stats on the server.
guarded("Ascend", {}, 1, function(player, data)
	if Rules.ascend(Config, data) then
		analytics.custom(player, "Rebirth", data.ascensions)
		analytics.onboarding(player, "FirstRebirth")
	end
end)

guarded("Transform", {}, 1, function(player, data)
	if Raid.transform(Config, data, workspace:GetServerTimeNow()) then
		moments.mark("transform", data.transform.tier, player)
		analytics.custom(player, "Transformed", 1)
	end
end)

local techniqueIds = {}
for _, technique in Config.techniques do
	table.insert(techniqueIds, technique.id)
end
-- PvP duels: one intent accepts a pending invite, or else challenges the nearest free player
-- (the server picks; the client names no target). While dueling, hits go to the duel.
local duels, duelSync = Duel.new(), remote("DuelSync")
local function showFight(fight: any)
	for _, each in fight.players do
		local other = if fight.players[1] == each then fight.players[2] else fight.players[1]
		duelSync:FireClient(each, {
			opponent = other.DisplayName,
			health = fight.health[each],
			theirs = fight.health[other],
		})
	end
end
guarded("Duel", {}, 2, function(player)
	local now = workspace:GetServerTimeNow()
	if duels.invites[player] then
		local fight = Duel.accept(Config, duels, player, now)
		if fight then
			showFight(fight)
		end
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local nearest, best = nil, 30 -- studs
	for _, other in Players:GetPlayers() do
		local theirs = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other ~= player and root and theirs and not duels.fights[other] then
			local distance = ((theirs :: BasePart).Position - (root :: BasePart).Position).Magnitude
			nearest, best = if distance < best then other else nearest, math.min(best, distance)
		end
	end
	if nearest and Duel.challenge(duels, player, nearest, now) then
		duelSync:FireClient(nearest, { invite = player.DisplayName })
	end
end)

local function duelHit(player: Player, data: any, id: string)
	local fight = duels.fights[player]
	local damage, winner, loser =
		Duel.hit(Config, duels, player, data, id, workspace:GetServerTimeNow())
	if damage > 0 and not winner then
		showFight(fight)
	end
	if not winner then
		return
	end
	local owner = saves.get(winner)
	local coins = if owner then Duel.reward(Config, owner, os.time() // 86400) else 0
	if owner and coins > 0 then
		economy:apply(winner, owner, { currency = Config.coins, amount = coins, reason = "Duel" })
	end
	analytics.custom(winner, "DuelWon", coins)
	duelSync:FireClient(winner, { won = coins })
	duelSync:FireClient(loser, { lost = true })
end

guarded("Hit", { Validate.oneOf(techniqueIds) }, 4, function(player, data, id)
	if duels.fights[player] then
		duelHit(player, data, id)
		return
	end
	if Raid.hit(Config, raid, data, player, id, workspace:GetServerTimeNow()) == 0 then
		return
	end
	onboarding.did(player, "Hit")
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
			earned(owed.player, owner, raid.boss.id)
			analytics.onboarding(owed.player, "FirstCollect")
			onboarding.rewarded(owed.player)
			moments.mark("boss-kill", raid.boss.id, owed.player)
		end
	end
	analytics.custom(player, "RaidCleared", raidIndex)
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
	local trained = false
	for _, value in data.stats do
		trained = trained or value > 0
	end
	onboarding.start(player, trained or economy:balance(data, Config.coins) > 0)
	-- Return hooks: coins for the time away; the streak sits on the panel to claim.
	local away = Rules.offline(Config, data, os.time())
	if away > 0 then
		economy:apply(player, data, { currency = Config.coins, amount = away, reason = "Offline" })
	end
	live.push(player)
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
-- Once a second: the offline clock, the onboarding guarantee and hints.
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			if data then
				data.seenAt = os.time() -- the offline clock, kept fresh in case the server stops
			end
			onboarding.tick(player)
			onboarding.publish(player)
		end
	end
end)

-- Global power board (show-off goal): total stats, written by the server every minute and on
-- leave; every minute each player gets the top three plus their own row and gap.
local board = Leaderboards.new(
	DataStoreService:GetOrderedDataStore(`{Config.name}_Power`),
	{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
)
local boardSync = remote("BoardSync")
remote("LeaderboardRequest")
remote("LeaderboardSync")
Leaderboards.serve(remotes, { topPower = board })
-- Badges award on marked moments; boards serve on request through guarded remotes (#327).
local badgeIds: { [string]: number } = {}
-- The spec's badges, if any (games add them; the template ships none).
local badgeDefs: { any } = (Config :: any).badges or {}
for _, badge in badgeDefs do
	badgeIds[badge.id] = badge.badgeId or 0 -- placeholder until publish creates it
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
	config = Config :: any,
	saves = saves,
	badges = badges,
	leaderboards = { topPower = board },
})
local names: { [number]: string } = {}
task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			if data then
				board.submit(player.UserId, Rules.total(Config, data))
			end
		end
		local entries = board.top(1)
		for _, entry in entries do
			if not names[entry.userId] then
				local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, entry.userId)
				names[entry.userId] = if ok then name else tostring(entry.userId)
			end
			entry.name = names[entry.userId]
		end
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			if data then
				local viewer = {
					userId = player.UserId,
					name = player.DisplayName,
					score = Rules.total(Config, data),
				}
				boardSync:FireClient(player, Rules.boardRows(entries, viewer, 3))
			end
		end
		task.wait(60)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local opponent = Duel.leave(duels, player) -- a forfeit pays nothing
	if opponent then
		duelSync:FireClient(opponent, { forfeit = true })
	end
	local data = saves.get(player)
	if data then
		task.spawn(board.submit, player.UserId, Rules.total(Config, data))
	end
	analytics.left(player)
	onboarding.left(player)
	milestones.forget(player)
	badges.forget(player)
	saves.release(player)
end)
