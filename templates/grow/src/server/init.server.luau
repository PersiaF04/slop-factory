-- Grow server: plots, the seed shop, planting, harvest, the sell stand, expansion and passes.
-- Server authority: clients send intents (a bed number, a seed id) checked by Validate; the
-- server owns stock, timers, rolls and coins. Restock Now is granted once per receipt.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Grow.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local LiveOps = require(Framework.LiveOps)
local Leaderboards = require(Framework.Leaderboards)
local MapKit = require(Framework.MapKit)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Grow.Rules)
local Trade = require(ReplicatedStorage.Grow.Trade)
local Trades = require(Framework.Trades)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Social = require(Framework.Social)
local Validate = require(Framework.Validate)
local Visits = require(Framework.Visits)
local World = require(script.World)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Rules.defaults(Config)
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#324)
			return defaults
		end)(),
		migrations = Rules.migrations,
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
-- The spec's social block: friends in the server speed growth, invites pay once per save.
local social =
	Social.new({ social = Config.social, economy = economy, players = Players, data = saves.get })
local coins = Config.currencies[1]
-- First minute: one full grow loop, then aim to expand. The guarantee pays for a first seed.
local onboarding = Onboarding.new({
	steps = {
		{ id = "BuySeed", hint = `Buy a {Config.seeds[1].name} seed at the shop` },
		{ id = "Plant", hint = "Plant it in an empty bed" },
		{ id = "Harvest", hint = "Harvest it when it is ripe" },
		{ id = "Sell", hint = "Step on the sell stand to sell your crop" },
	},
	nextGoal = "Expand your plot for more beds",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			local amount = Config.seeds[1].cost * Config.slots -- a first seed for every bed
			economy:apply(player, data, { currency = coins, amount = amount, reason = "Gameplay" })
		end
	end,
})
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
	actions = Rules.actions(Config, os.time),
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

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)
-- Server -> client: the player's own garden, shop and the current weather.
local sync = Instance.new("RemoteEvent")
sync.Name, sync.Parent = "GardenSync", remotes

-- Live ops: the daily coin streak pays on a ClaimStreak tap (StreakSync out; a missed day
-- pauses it) and LiveConfig events boost sales through the `event` source.
local multipliers: { [string]: { number } } = {}
local live = LiveOps.start({
	config = Config.liveops,
	saves = saves,
	economy = economy,
	multipliers = multipliers,
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)
local function eventBoost(): number
	local boost, bonuses: { number } = 0, multipliers.event or {}
	for _, bonus in bonuses do
		boost += bonus
	end
	return boost
end

local drawGarden: (Player, any) -> () -- defined with the plots below

local function push(player: Player, data: any)
	drawGarden(player, data)
	local now = os.time()
	local view = Rules.view(Config, data, (perks(player)), now)
	local streak = live.view(player)
	view.daily = Rules.daily(Config, data, if streak.ready then streak.day else 0)
	sync:FireClient(player, view)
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
	if Rules.buySeed(Config, economy, player, data, id, os.time()) then
		onboarding.did(player, "BuySeed")
	end
end)
-- Game feel (#295): one event per confirmed action tells the owner's client what to play; a
-- harvest tapped too early is the comedy block's funny fail, at most every 3 seconds.
local feel = Instance.new("RemoteEvent")
feel.Name, feel.Parent = "GrowFeel", remotes
local lastFail: { [Player]: number } = {}

remote("Plant", { bedCheck, Validate.oneOf(seedIds) }, function(player, data, bed, id)
	local bonus, growth = perks(player)
	local timer = growth / (1 + social.bonus(player)) -- friends nearby grow crops faster
	if Rules.plant(Config, data, bed, id, os.time(), timer, bonus) then
		feel:FireClient(player, "Plant", 0)
		onboarding.did(player, "Plant")
	end
end)
remote("Harvest", { bedCheck }, function(player, data, bed)
	local weather = Rules.weather(Config, os.time())
	local crop = Rules.harvest(Config, data, bed, os.time(), roll, weather and weather.boost)
	if crop then
		local worth = Rules.value(Config, crop, data)
		feel:FireClient(player, if crop.mutation then "Wow" else "Harvest", worth, crop.mutation)
		if Rules.announces(Config, crop.mutation) then
			local seed = Rules.seed(Config, crop.seed).name
			for _, other in Players:GetPlayers() do
				if other ~= player then
					feel:FireClient(other, "Rare", 0, player.DisplayName, crop.mutation, seed)
				end
			end
		end
		moments.mark("harvest", nil, player)
		onboarding.did(player, "Harvest")
	elseif data.beds[tostring(bed)] and os.clock() - (lastFail[player] or -math.huge) >= 3 then
		lastFail[player] = os.clock()
		feel:FireClient(player, "Fail", 0)
	end
end)
remote("Expand", {}, function(player, data)
	if Rules.expand(Config, economy, player, data) then
		moments.mark("milestone", tostring(data.extraSlots), player) -- the garden grew
	elseif Rules.addCompost(Config, economy, player, data) then -- a full plot composts instead
		moments.mark("milestone", `compost {data.compost}`, player)
	end
end)

-- One plot per player in a row; standing on the plot's sell stand sells every crop.
local plots = table.create(Config.plots, false)
local plotOf: { [Player]: Part } = {}
local soilOf: { [Player]: { Part } } = {}
local SOIL, LEAF = Color3.fromRGB(92, 64, 51), Color3.fromRGB(64, 160, 72)
local RIPE = Color3.fromHex(Config.theme.accent)

-- The world from the spec (#731): the commons (spawn, seed shop, sell cart, compost heap)
-- under World/, the sky themed from spec.theme; each player's plot floor parents into
-- World.Plots so the village stays one model.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.UDim2, rbx.Enum = UDim2, Enum
local world = World.build(Config, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)

-- Each garden is drawn in the world so neighbours see it grow: a soil patch per bed and a
-- plant that rises with its growth and glows in the theme accent once ripe.
function drawGarden(player: Player, data: any)
	local floor = plotOf[player]
	if not floor then
		return
	end
	local soil = soilOf[player] or {}
	soilOf[player] = soil
	local now = os.time()
	for bed = 1, Rules.slots(Config, data, (perks(player))) do
		if not soil[bed] then
			local x, z = Rules.bedOffset(bed)
			local patch = Instance.new("Part")
			patch.Name, patch.Anchored, patch.Size = `Bed{bed}`, true, Vector3.new(8, 1, 8)
			patch.Color, patch.Material = SOIL, Enum.Material.Ground
			patch.Position, patch.Parent = floor.Position + Vector3.new(x, 1, z), floor
			soil[bed] = patch
		end
		local patch, planting = soil[bed], data.beds[tostring(bed)]
		local found = patch:FindFirstChild("Plant") :: Part?
		if not planting then
			if found then
				found:Destroy()
			end
			continue
		end
		local plant: Part = found or Instance.new("Part")
		plant.Name, plant.Anchored, plant.CanCollide = "Plant", true, false
		plant.Parent = patch
		local progress = Rules.progress(planting, now)
		local height = Rules.plantHeight(progress)
		plant.Size = Vector3.new(2, height, 2)
		plant.Position = patch.Position + Vector3.new(0, 0.5 + height / 2, 0)
		plant.Color = if progress >= 1 then RIPE else LEAF
		plant.Material = if progress >= 1 then Enum.Material.Neon else Enum.Material.Grass
	end
end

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
		local earned = if data and hit.Parent == player.Character
			then Rules.sell(Config, economy, player, data, eventBoost())
			else 0
		if data and earned > 0 then
			feel:FireClient(player, "Sell", earned)
			analytics.onboarding(player, "FirstCollect")
			onboarding.rewarded(player)
			onboarding.did(player, "Sell")
			push(player, data)
		end
	end)
	floor.Parent = world.plots
	plotOf[player] = floor
	local function spawnOnPlot(character: Model)
		character:PivotTo(floor.CFrame + Vector3.new(0, 5, 0))
	end
	player.CharacterAdded:Connect(spawnOnPlot)
	if player.Character then
		spawnOnPlot(player.Character)
	end
end

-- Garden visits: hop to another plot to watch it grow (spec social.visits says who may; the
-- framework default is friends). Visitors only look: every intent acts on the sender's save.
local function plotSpawn(host: Player): CFrame?
	local floor = plotOf[host]
	return floor and floor.CFrame + Vector3.new(0, 5, 0)
end
local visits = Visits.new({
	settingOf = function()
		return ((Config :: any).social or {}).visits
	end,
	isFriends = function(a, b)
		local ok, friends = pcall(a.IsFriendsWith, a, b.UserId)
		return ok and friends == true
	end,
	spawnOf = plotSpawn,
})
remote("Visit", { Validate.integer(1, 2 ^ 53) }, function(player, _, hostId)
	local host = Players:GetPlayerByUserId(hostId)
	local at = if host == player
		then plotSpawn(player)
		elseif host then visits.request(player, host)
		else nil
	if at and player.Character then
		player.Character:PivotTo(at)
	end
end)

-- Crop trades: both players ask each other, offer crops by variant key, then both confirm.
-- Grow's Trade re-checks both saves at the swap, so a sold or traded crop never moves twice.
local asked: { [Player]: Player } = {}
local tradeOf: { [Player]: any } = {}
local tradeSync = Instance.new("RemoteEvent")
tradeSync.Name, tradeSync.Parent = "TradeSync", remotes
local function syncTrade(trade: any, open: boolean)
	for _, side in trade.players do
		tradeOf[side] = if open then trade else nil
		tradeSync:FireClient(side, if open then Trade.view(trade, side) else nil)
		local data = saves.get(side)
		if data then
			push(side, data)
		end
	end
end
remote("TradeAsk", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local other = Players:GetPlayerByUserId(userId)
	if other and saves.get(other) and not tradeOf[player] and not tradeOf[other] then
		if Trades.ask(asked, player, other) then
			syncTrade(Trade.new(player, other), true)
		end
	end
end)
remote(
	"TradeOffer",
	{ Validate.list(Validate.string(48), Trade.SIZE) },
	function(player, data, keys)
		local trade = tradeOf[player]
		if trade and Trade.offer(trade, player, data, keys) then
			syncTrade(trade, true)
		end
	end
)
remote("TradeConfirm", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		local a, b = trade.players[1], trade.players[2]
		local datas = { [a] = saves.get(a), [b] = saves.get(b) }
		syncTrade(trade, Trade.confirm(Config, trade, player, datas) == "waiting")
	end
end)
remote("TradeCancel", {}, function(player)
	if tradeOf[player] then
		syncTrade(tradeOf[player], false)
	end
end)

-- Every few seconds: restock due shops and refresh each garden (growth and weather).
task.spawn(function()
	while true do
		task.wait(3)
		for player in plotOf do
			onboarding.tick(player)
			onboarding.publish(player)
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
		warn(`no free plot: kicking {player.Name}`)
		player:Kick("No free plot on this server, please rejoin.")
		return
	end
	analytics.joined(player)
	local grown = next(data.seeds) ~= nil or next(data.beds) ~= nil or next(data.crops) ~= nil
	local returning = grown or data.extraSlots > 0 or economy:balance(data, coins) > 0
	onboarding.start(player, returning)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name, value.Value, value.Parent = currency, economy:balance(data, currency), stats
	end
	stats.Parent = player
	social.join(player, data, returning)
	buildPlot(player, index)
	push(player, data)
	live.push(player)
end

-- Garden-size leaderboard plus spec badges on marked moments (#324): the board serves the
-- client panel through the guarded LeaderboardRequest remote.
local board = Leaderboards.new(
	DataStoreService:GetOrderedDataStore(`{Config.name}_Gardens`),
	{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
)
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
end
Leaderboards.serve(remotes, { topGardens = board })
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
	leaderboards = { topGardens = board },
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
	Rules.release(plots, player)
	soilOf[player] = nil
	lastFail[player] = nil
	asked[player] = nil
	if tradeOf[player] then
		syncTrade(tradeOf[player], false)
	end
	if plotOf[player] then
		plotOf[player]:Destroy()
		plotOf[player] = nil
	end
	social.leave(player)
	saves.release(player)
end)
