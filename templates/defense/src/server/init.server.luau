-- Tower defence server: saves, the economy and one co-op match per server. The match runs in
-- Sim on the server; clients send intents through guarded remotes and only display state.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Defense.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local LiveOps = require(Framework.LiveOps)
local Leaderboards = require(Framework.Leaderboards)
local LiveEvents = require(Framework.LiveEvents)
local Economy = require(Framework.Economy)
local Kit = require(ReplicatedStorage.Defense.Kit)
local MapKit = require(Framework.MapKit)
local Meta = require(ReplicatedStorage.Defense.Meta)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Odds = require(Framework.Odds)
local Onboarding = require(Framework.Onboarding)
local RandomPolicy = require(Framework.RandomPolicy)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local RewardFx = require(Framework.RewardFx)
local Rules = require(ReplicatedStorage.Defense.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Sim = require(ReplicatedStorage.Defense.Sim)
local Trade = require(ReplicatedStorage.Defense.Trade)
local Trades = require(Framework.Trades)
local Validate = require(Framework.Validate)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Meta.defaults(Config)
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#327)
			return defaults
		end)(),
		migrations = Meta.migrations,
	}),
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
local analytics = Analytics.new()
local coinCurrency = Config.rewards.currency
-- First minute: start a match, place a unit, send the first wave, then win a match. The
-- guarantee pays one wave's Coins.
local onboarding = Onboarding.new({
	steps = {
		{ id = "StartMatch", hint = "Pick a difficulty to start a match" },
		{ id = "Place", hint = "Tap a glowing spot to place a unit" },
		{ id = "StartWave", hint = "Tap Next wave to send the enemies" },
	},
	nextGoal = "Win a match for a big Coins reward",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			local amount = Config.rewards.perWave
			economy:apply(
				player,
				data,
				{ currency = coinCurrency, amount = amount, reason = "Gameplay" }
			)
		end
	end,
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

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#342).
Accessibility.serve(saves, event)

-- Badges award on marked moments; boards serve on request through guarded remotes (#327).
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	event(name)
end
Leaderboards.serve(remotes, {})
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
	leaderboards = {},
})

-- Live ops (#337): the daily streak pays Coins on a ClaimStreak tap (StreakSync out) and
-- LiveConfig events show on the panel. The weekend boost stays a local LiveEvents rule,
-- so the multiplier stack is empty.
local multipliers: { [string]: { number } } = {}
local live = LiveOps.start({
	config = Config.liveops,
	saves = saves,
	economy = economy,
	multipliers = multipliers,
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)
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

-- Lobby (#93): summons are paid random items, so restricted players can't summon; anyone can
-- buy a chosen unit at its average summon cost. Profiles sync to their owner after changes.
local profileSync = event("ProfileSync")
local collection = Collectibles.new(Config.collection)
local pitySpec = Meta.pitySpec(Config)
local pools = { all = collection, pity = pitySpec and Collectibles.new(pitySpec) }
local rng = Random.new()
local policy = RandomPolicy.new(function(player)
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end)
local summonPaid = Meta.rollSources(Config)[1].paid
local streakRewards = Config.liveops.streak.rewards
local function sync(player: Player, data: any, away: number?)
	player:SetAttribute("SummonRestricted", summonPaid and policy.restricted(player))
	local streak = if data.daily then data.daily.streak else 0
	profileSync:FireClient(player, {
		units = data.units,
		loadout = data.loadout,
		streak = streak,
		dry = data.dry,
		tomorrow = streakRewards[streak % #streakRewards + 1],
		away = away,
	})
end

local function lobby(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	remote(name, checks, function(player, data, ...)
		handler(player, data, ...)
		sync(player, data)
	end)
end
-- Show-off (#295 social fuel): a Rare-or-better summon is toasted to the whole server.
local toasts = event("RewardToast") -- ({ player, item, rarity }) to everyone
lobby("Summon", {}, function(player, data)
	if not (summonPaid and policy.restricted(player)) then -- the lookup may yield: before spending
		local unit, dry = Meta.pityRoll(Config, pools, data.dry, function(pool)
			return Odds.roll(pool, 1, function()
				return rng:NextNumber()
			end)
		end)
		if Meta.summon(Config, economy, player, data, unit.id) then
			data.dry = dry
			local pull = { player = player.DisplayName, item = unit.name, rarity = unit.rarity }
			RewardFx.toast(toasts, Config.collection.rarities, pull)
		end
	end
end)
lobby("BuyUnit", { Validate.oneOf(unitIds) }, function(player, data, unitId)
	local id, price = RandomPolicy.purchase(true, collection, Config.summon.cost, unitId, function()
		return unitId
	end)
	if id then
		Meta.summon(Config, economy, player, data, id, price)
	end
end)
lobby("LevelUp", { Validate.oneOf(unitIds) }, function(player, data, unitId)
	Meta.levelUp(Config, economy, player, data, unitId)
end)
lobby("Ascend", { Validate.oneOf(unitIds) }, function(player, data, unitId)
	Meta.ascend(Config, economy, player, data, unitId)
end)
lobby("SetLoadout", { Meta.idList(8) }, function(player, data, ids)
	Meta.setLoadout(data, ids, Meta.loadoutSlots(Config, owns(player)))
end)

-- Unit trading (Trade): two players tap Trade on each other, offer up to Trade.SIZE units,
-- then both confirm. When summons are paid, units are paid items (#93): a trade needs
-- PolicyService's IsPaidItemTradingAllowed for both players (a failed lookup means no).
local asked: { [Player]: Player } = {}
local tradeOf: { [Player]: any } = {}
local paidTrading: { [Player]: boolean } = {}
local function tradingAllowed(player: Player): boolean
	if not summonPaid then
		return true
	elseif paidTrading[player] == nil then
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if not ok then
			return false
		end
		paidTrading[player] = info.IsPaidItemTradingAllowed == true
	end
	return paidTrading[player]
end
local tradeSync = event("TradeSync")
local function syncTrade(trade: any, open: boolean)
	for index, player in trade.players do
		local other = trade.players[3 - index]
		tradeOf[player] = if open then trade else nil
		tradeSync:FireClient(player, if open then Trade.view(Config, trade, player, other) else nil)
		local data = saves.get(player)
		if data then
			sync(player, data)
		end
	end
end
remote("TradeAsk", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local other = Players:GetPlayerByUserId(userId)
	if not (other and saves.get(other) and tradingAllowed(player) and tradingAllowed(other)) then
		return -- the policy lookups may yield: busy checks come after
	end
	if not tradeOf[player] and not tradeOf[other] and Trades.ask(asked, player, other) then
		syncTrade(Trade.new(player, other), true)
	end
end)
remote("TradeOffer", { Validate.list(Validate.string(32), Trade.SIZE) }, function(player, data, ids)
	local trade = tradeOf[player]
	if trade and Trade.offer(trade, player, data, ids) then
		syncTrade(trade, true)
	end
end)
remote("TradeConfirm", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		syncTrade(trade, Trade.confirm(Config, trade, player, saves.get) == "waiting")
	end
end)
remote("TradeCancel", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		syncTrade(trade, false)
	end
end)

remote("StartMatch", { Validate.oneOf(difficultyIds) }, function(starter, _, difficultyId)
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
	onboarding.did(starter, "StartMatch")
end)

remote("StartWave", {}, function(player)
	if match and Sim.startWave(Config, match) then
		onboarding.did(player, "StartWave")
	end
end)

remote(
	"Place",
	{ Validate.oneOf(unitIds), Validate.integer(1, #Config.map.spots) },
	function(player, data, unitId, spot)
		if match then
			if Rules.place(Config, match, player, data.loadout, unitId, spot) then
				onboarding.did(player, "Place")
			end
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
	local events = Sim.step(Config, match, dt * speed, function(owner, unitId)
		local data = saves.get(owner)
		return if data then Meta.damageBonus(Config, data, unitId) else 0
	end)
	for _, moment in events do
		for _, player in match.players do -- co-op: every player in the match marks it
			moments.mark(moment.kind, moment.detail, player)
		end
	end
	sinceSync += dt
	if sinceSync >= 0.2 or match.result then
		sinceSync = 0
		matchSync:FireAllClients(Sim.snapshot(match, userId))
	end
	if match.result then
		local boost = Meta.eventBoost(Config, LiveEvents, os.time())
		local coins = Meta.reward(Config, match) * (1 + boost)
		local gems = Meta.summonReward(Config, match)
		for _, player in match.players do
			local data = saves.get(player)
			if data then
				local paid = math.floor(coins * Meta.coinBonus(Config, data)) -- ascensions
				economy:apply(
					player,
					data,
					{ currency = Config.rewards.currency, amount = paid, reason = "Gameplay" }
				)
				if gems > 0 then
					economy:apply(
						player,
						data,
						{ currency = Config.summon.currency, amount = gems, reason = "Gameplay" }
					)
				end
				if coins > 0 then
					analytics.onboarding(player, "FirstCollect")
					onboarding.rewarded(player)
				end
			end
		end
		match = nil
	end
end)

-- The map, built once from the spec by the kit: ground, path and seeded scenery.
local layout = Kit.layout(Config, MapKit)
local map = Instance.new("Folder")
map.Name = "Map"
local function block(
	size: Vector3,
	x: number,
	y: number,
	z: number,
	colour: { number },
	name: string
)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Size = name, true, size
	part.Position, part.Color =
		Vector3.new(x, y, z), Color3.fromRGB(colour[1], colour[2], colour[3])
	part.Parent = map
end
block(
	Vector3.new(layout.ground.size, 1, layout.ground.size),
	layout.ground.x,
	-1,
	layout.ground.z,
	layout.ground.colour,
	"Ground"
)
for _, tile in layout.path.tiles do
	block(Vector3.new(4, 0.2, 4), tile[1], -0.4, tile[2], layout.path.colour, "Path")
end
for _, prop in layout.props do
	block(Vector3.new(3, 4, 3) * prop.scale, prop.x, 1.5, prop.z, layout.propColour, prop.prop)
end
map.Parent = workspace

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
	-- The overnight supply cache, paid once on join from the server clock ("while you were away").
	local away = Meta.offline(Config, data.seenAt, os.time())
	data.seenAt = os.time()
	if away > 0 then
		economy:apply(player, data, { currency = coinCurrency, amount = away, reason = "Gameplay" })
	end
	sync(player, data, away)
	live.push(player)
	analytics.joined(player)
	local gems = economy:balance(data, Config.summon.currency)
	onboarding.start(player, gems > 0 or economy:balance(data, coinCurrency) > 0)
end)

-- Once a second: the onboarding guarantee and hints (the streak pays on a claim tap
-- through LiveOps).
task.spawn(function()
	while true do
		task.wait(1)
		-- The live weekend boost, for every client's HUD (the server pays it at match end).
		ReplicatedStorage:SetAttribute("EventBoost", Meta.eventBoost(Config, LiveEvents, os.time()))
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			if data then
				data.seenAt = os.time() -- saved with the profile: the cache counts from here
			end
			onboarding.tick(player)
			onboarding.publish(player)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local trade = tradeOf[player]
	if trade then
		syncTrade(trade, false)
	end
	paidTrading[player] = nil
	for asker, target in asked do
		if asker == player or target == player then
			asked[asker] = nil
		end
	end
	analytics.left(player)
	onboarding.left(player)
	policy.forget(player)
	milestones.forget(player)
	badges.forget(player)
	saves.release(player)
end)
