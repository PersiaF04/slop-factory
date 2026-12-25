-- Collector server: wires the framework, the belt and the bases to this game's Config.
-- Server authority lives here; clients only send intents through guarded remotes.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Collector.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local Economy = require(Framework.Economy)
local Heist = require(ReplicatedStorage.Collector.Heist)
local Kit = require(ReplicatedStorage.Collector.Kit)
local MapKit = require(Framework.MapKit)
local Inventory = require(Framework.Inventory)
local Leaderboards = require(Framework.Leaderboards)
local LiveEvents = require(Framework.LiveEvents)
local LiveOps = require(Framework.LiveOps)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Rebirth = require(Framework.Rebirth)
local Remote = require(Framework.Remote)
local RewardFx = require(Framework.RewardFx)
local Rules = require(ReplicatedStorage.Collector.Rules)
local SaveSchema = require(Framework.SaveSchema)
local StealShield = require(Framework.StealShield)
local Trades = require(Framework.Trades)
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
			defaults.badges = {} -- Badges.award records earned ids here (#327)
			defaults.pendingTrades = {} -- Trades journal; finished on load (#583)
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
-- Refreshes the player list's rebirths and index (Cash follows every economy change).
local function showStats(player: Player, data: any)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	for _, stat in Rules.leaderstats(Config, data) do
		local value = stats:FindFirstChild(stat.name)
		if value then
			(value :: IntValue).Value = stat.value
		end
	end
end
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
})
local collection = Collectibles.new(Config.collection)
-- social.stealShield: seconds a robbed base can't be robbed again, so no one is farmed.
local shieldSeconds = Config.social and Config.social.stealShield
local heist = Heist.new(if shieldSeconds then StealShield.new({ seconds = shieldSeconds }) else nil)
local belt = { offers = {}, next = 0 }
local plotOf: { [Player]: number } = {}
local rng = Random.new()
local analytics = Analytics.new()
-- The spec's social block: friends in the server add income, invites pay once per save.
local social =
	Social.new({ social = Config.social, economy = economy, players = Players, data = saves.get })
-- First minute: buy off the belt, place it, then hunt a rarer one. The guarantee pays for
-- the cheapest priced character.
local cheapest = math.huge
for _, item in Config.collection.collectibles do
	cheapest = if item.value > 0 then math.min(cheapest, item.value) else cheapest
end
local onboarding = Onboarding.new({
	steps = {
		{ id = "Buy", hint = "Buy a character off the belt" },
		{ id = "Place", hint = `Place it in your base to earn {Config.cash}` },
	},
	nextGoal = "Collect a Rare from the belt",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		local amount = if cheapest < math.huge then cheapest else 100
		if data then
			economy:apply(
				player,
				data,
				{ currency = Config.cash, amount = amount, reason = "Gameplay" }
			)
		end
	end,
})

-- One Inventory per slot count: the Extra Slots pass raises a player's base slots.
local inventories: { [number]: any } = {}
local function inventoryFor(player: Player): any
	local slots = Rules.slots(Config, function(passId)
		return passes.owns(player, passId)
	end)
	inventories[slots] = inventories[slots]
		or Inventory.new({ collection = collection, capacity = Config.base.storage, slots = slots })
	return inventories[slots]
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local function event(name: string): RemoteEvent
	local remoteEvent = Instance.new("RemoteEvent")
	remoteEvent.Name = name
	remoteEvent.Parent = remotes
	return remoteEvent
end
-- Server -> client: the player's own inventory, and everyone's bases plus the belt.
-- GoalSync: the player's HUD goals and index (Rules.goals), once a second.
local inventorySync, worldSync = event("InventorySync"), event("WorldSync")
local goalSync = event("GoalSync")
local awaySync = event("AwaySync") -- offline earnings paid on join
-- Fx: (action, character id?) for a confirmed moment, so the client can play its feedback.
local fx = event("Fx")
-- RewardToast: a Rare or rarer character bought or stolen, told to the whole server.
local rewardToast = event("RewardToast")
local function showOff(player: Player, id: string)
	local character = collection.byId[id]
	RewardFx.toast(rewardToast, Config.collection.rarities, {
		player = player.DisplayName,
		item = character.name,
		rarity = character.rarity,
	})
end

-- Live ops: the `event` source of the multiplier stack (income adds its sum, with the local
-- weekend boost), the daily streak (ClaimStreak in, StreakSync out) and LiveConfig events.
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
	local boost = Rules.eventBoost(Config, LiveEvents, os.time())
	local bonuses: { number } = multipliers.event or {}
	for _, bonus in bonuses do
		boost += bonus
	end
	return boost
end

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340).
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

local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	event(name).OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(5, 4),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
				inventorySync:FireClient(player, data.inventory)
			end
		end,
	}))
end

-- Bases sit in a row; a player takes the lowest free plot while in this server.
local function basePosition(plot: number): Vector3
	local x, z = Rules.baseCenter(plot)
	return Vector3.new(x, 0, z)
end

local lastFumble: { [Player]: number } = {}
remote("Buy", { Validate.string(16) }, function(player, data, offerUid)
	local offer = belt.offers[offerUid]
	local now = os.clock()
	local uid, why =
		Rules.buy(Config, economy, inventoryFor(player), player, data, belt, offerUid, now)
	if not uid and offer and Rules.fumbles(why, lastFumble[player], now) then
		lastFumble[player] = now
		fx:FireClient(player, "Raspberry", offer.id) -- funny fail: nothing is spent
	elseif uid then
		onboarding.did(player, "Buy")
		fx:FireClient(player, "Buy", offer.id)
		showOff(player, offer.id)
	end
end)

remote("Place", { Validate.string(16), Validate.boolean() }, function(player, data, uid, placed)
	if not Heist.carried(heist, player)[uid] then
		if inventoryFor(player):setEquipped(data, uid, placed) and placed then
			onboarding.did(player, "Place")
		end
	end
end)

-- Server-measured distance from a player's character to a point (huge when not spawned).
local function distance(player: Player, point: Vector3): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root then ((root :: BasePart).Position - point).Magnitude else math.huge
end

remote("Lock", {}, function(player)
	Heist.lock(Config, heist, player, os.clock())
end)

remote(
	"Grab",
	{ Validate.integer(1, 2 ^ 53), Validate.string(16) },
	function(player, _, userId, uid)
		local victim = Players:GetPlayerByUserId(userId)
		local victimData = victim and plotOf[victim] and saves.get(victim)
		if victimData then
			local reach = distance(player, basePosition(plotOf[victim]))
			if Heist.grab(Config, heist, player, victim, victimData, uid, reach, os.clock()) then
				fx:FireClient(player, "Grab", victimData.inventory[uid].id)
			end
		end
	end
)

remote("Deliver", {}, function(player, data)
	local inventory = inventoryFor(player) -- may yield on a first pass lookup: before the steal
	local steal = heist.steals[player]
	local victimData = steal and saves.get(steal.victim)
	if victimData and plotOf[player] then
		local home = distance(player, basePosition(plotOf[player]))
		if Heist.deliver(Config, heist, inventory, player, data, victimData, home, os.clock()) then
			fx:FireClient(player, "Deliver", steal.id)
			fx:FireClient(steal.victim, "Steal", steal.id)
			showOff(player, steal.id)
			moments.mark("steal", steal.id, player)
			if collection.byId[steal.id].rarity ~= Config.collection.rarities[1].name then
				moments.mark("rare-pull", steal.id, player) -- a Rare or rarer goofball made it home
			end
		end
		inventorySync:FireClient(steal.victim, victimData.inventory)
	end
end)

-- Visits: the host's setting decides who may come and look. Every base intent above acts only
-- on the sender's own base and save, so a visitor can't act on the host's base.
local visits = Visits.new({
	settingOf = function(host)
		local data = saves.get(host)
		return if data then Rules.visitSetting(Config, data) :: any else "nobody"
	end,
	isFriends = function(a, b)
		local ok, friends = pcall(a.IsFriendsWith, a, b.UserId)
		return ok and friends
	end,
	spawnOf = function(host)
		return plotOf[host] and basePosition(plotOf[host])
	end,
})
remote("Visit", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local host = Players:GetPlayerByUserId(userId)
	local spawn = host and visits.request(player, host)
	if spawn and player.Character then
		player.Character:PivotTo(CFrame.new(spawn + Vector3.new(0, 4, 0)))
	end
end)
remote("VisitSetting", { Validate.oneOf(Visits.SETTINGS) }, function(player, data, setting)
	data.visits = setting
	player:SetAttribute("Visits", setting)
end)

-- Defend: the owner tags a thief within reach and the character goes straight back.
remote("Tag", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local thief = Players:GetPlayerByUserId(userId)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if thief and root then
		local reach = distance(thief, (root :: BasePart).Position)
		if Heist.defend(Config, heist, player, thief, reach) then
			fx:FireClient(player, "Tag")
			fx:FireClient(thief, "Tagged")
		end
	end
end)

-- Trades (#5): both players ask each other, offer stored characters, then both confirm.
-- Placed (and so carried) characters can't be offered: Trades refuses equipped items.
local tradeInventory =
	Inventory.new({ collection = collection, capacity = Config.base.storage, slots = 0 })
local trades = Trades.new({
	inventory = tradeInventory,
	getData = saves.get,
	-- Trade journal (#583): the swap waits until both saves hold its record.
	persist = function(a, b)
		for _, player in { a, b } do
			saves.awaitSaved(player, function(saved)
				return next(saved.pendingTrades or {}) ~= nil
			end, 10)
		end
	end,
	maxValueRatio = Config.trade.maxValueRatio,
})
local asked: { [Player]: Player } = {}
local tradeOf: { [Player]: any } = {}
local tradeSync = event("TradeSync")

-- Sends each side its view: the other player, both offers (theirs as character ids), confirms.
local function syncTrade(trade: any, open: boolean)
	for index, player in trade.players do
		local other = trade.players[3 - index]
		local otherData = saves.get(other)
		local theirs = {}
		for _, uid in trade.offers[other] do
			local item = otherData and otherData.inventory[uid]
			table.insert(theirs, if item then item.id else "?")
		end
		tradeOf[player] = if open then trade else nil
		tradeSync:FireClient(
			player,
			if open
				then {
					with = other.UserId,
					mine = trade.offers[player],
					theirs = theirs,
					confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true },
				}
				else nil
		)
		local data = saves.get(player)
		if data then
			inventorySync:FireClient(player, data.inventory)
		end
	end
end

remote("TradeAsk", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local other = Players:GetPlayerByUserId(userId)
	if other and saves.get(other) and Trades.ask(asked, player, other) then
		local trade = trades.open(player, other)
		if trade then
			syncTrade(trade, true)
		end
	end
end)

remote(
	"TradeOffer",
	{ Validate.list(Validate.string(16), Config.trade.size) },
	function(player, _, uids)
		local trade = tradeOf[player]
		if trade and trades.offer(trade, player, uids) then
			syncTrade(trade, true)
		end
	end
)

remote("TradeConfirm", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		trades.confirm(trade, player)
		syncTrade(
			trade,
			not (trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]])
		)
	end
end)

-- Rebirth (#295): pays the cost and gives up every character for a lasting Cash bonus.
remote("Rebirth", {}, function(player, data)
	local busy = tradeOf[player] ~= nil
		or heist.steals[player] ~= nil
		or next(Heist.carried(heist, player)) ~= nil
	if
		Rules.rebirth(data, busy, function()
			return Rebirth.perform(Config.rebirth, economy, player, data)
		end)
	then
		player:SetAttribute("Rebirths", data.rebirths)
		analytics.custom(player, "Rebirth", data.rebirths)
		fx:FireClient(player, "Rebirth")
	end
end)

remote("TradeCancel", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		trades.close(trade)
		syncTrade(trade, false)
	end
end)

-- Every second: pay income, then send the shared world state to every client.
task.spawn(function()
	local sinceOffer = math.huge
	while true do
		task.wait(1)
		sinceOffer += 1
		if sinceOffer >= Config.belt.every then
			sinceOffer = 0
			Rules.addOffer(
				Config,
				belt,
				Collectibles.roll(collection, function()
					return rng:NextNumber()
				end).id,
				os.clock()
			)
		end
		local bases, boost = {}, eventBoost()
		for player, plot in plotOf do
			local data = saves.get(player)
			if data then
				local function owns(passId: number): boolean
					return passes.owns(player, passId)
				end
				local carried = Heist.carried(heist, player)
				local bonus = Rules.bonus(Config, data, owns, boost) + social.bonus(player)
				local amount = Rules.income(collection, data, carried, bonus)
				local _, eventText = Rules.returns(Config, data, boost)
				player:SetAttribute("Event", eventText)
				local slots = Rules.slots(Config, owns)
				goalSync:FireClient(player, Rules.goals(Config, collection, data, amount, slots))
				showStats(player, data)
				data.lastSeen = os.time()
				if amount > 0 then
					analytics.onboarding(player, "FirstCollect")
					onboarding.rewarded(player)
				end
				onboarding.tick(player)
				onboarding.publish(player)
				economy:apply(
					player,
					data,
					{ currency = Config.cash, amount = amount, reason = "Gameplay" }
				)
				local now = os.clock()
				local locked = Heist.isLocked(heist, player, now)
					or Heist.shielded(heist, player, now)
				bases[tostring(player.UserId)] = Rules.baseView(data, plot, carried, locked)
			end
		end
		worldSync:FireAllClients({ belt = belt.offers, bases = bases, now = os.clock() })
	end
end)

-- The map kit: ground and seeded scenery around a row of plots, one per possible player.
local layout = Kit.layout(Config, MapKit, Players.MaxPlayers)
local function colour(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end
local scenery = Instance.new("Folder")
scenery.Name = "Scenery"
local ground = Instance.new("Part")
ground.Name, ground.Anchored = "Ground", true
ground.Size = Vector3.new(layout.ground.size, 1, layout.ground.size)
ground.Position, ground.Color =
	Vector3.new(layout.ground.x, -1, layout.ground.z), colour(layout.ground.colour)
ground.Parent = scenery
for _, prop in layout.props do
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Size = prop.prop, true, Vector3.new(4, 6, 4) * prop.scale
	part.Position, part.Color = Vector3.new(prop.x, 2.5, prop.z), colour(layout.propColour)
	part.Orientation = Vector3.new(0, prop.rotation, 0)
	part.Parent = scenery
end
scenery.Parent = workspace

-- The world from the spec (#728): a plaza and the conveyor the belt rides on along the
-- walkway, the sky themed from spec.theme; base pads parent into World.Bases per player.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.UDim2, rbx.Enum = UDim2, Enum
local world = World.build(Config, MapKit, layout, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)

Players.PlayerAdded:Connect(function(player)
	local data = saves.load(player)
	if not data then
		return
	end
	Trades.recover(tradeInventory, data) -- a trade a crash cut short finishes the same on both sides
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, stat in Rules.leaderstats(Config, data) do
		local value = Instance.new("IntValue")
		value.Name, value.Value = stat.name, stat.value
		value.Parent = stats
	end
	stats.Parent = player
	live.push(player)
	local bonus = Rules.bonus(Config, data, function(passId)
		return passes.owns(player, passId)
	end)
	local away = Rules.offline(Config, collection, data, os.time(), bonus)
	if away > 0 then
		economy:apply(player, data, { currency = Config.cash, amount = away, reason = "Gameplay" })
		awaySync:FireClient(player, away)
	end
	player:SetAttribute("Rebirths", data.rebirths or 0)
	player:SetAttribute("Visits", Rules.visitSetting(Config, data))
	analytics.joined(player)
	local returning = next(data.inventory) ~= nil or economy:balance(data, Config.cash) > 0
	onboarding.start(player, returning)
	social.join(player, data, returning)
	local plot = Rules.freePlot(plotOf)
	plotOf[player] = plot
	local pad = Instance.new("Part")
	pad.Name, pad.Anchored, pad.Size = `Base{plot}`, true, Vector3.new(Kit.PAD[1], 1, Kit.PAD[2])
	pad.Position, pad.Color = basePosition(plot), colour(layout.padColour)
	pad.Parent = world.bases
	player.CharacterAdded:Connect(function(character)
		character:PivotTo(CFrame.new(basePosition(plot) + Vector3.new(0, 4, 0)))
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			Heist.drop(heist, player) -- the carried character goes back to its owner
		end)
	end)
	player:LoadCharacter()
	inventorySync:FireClient(player, data.inventory)
end)

Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	onboarding.left(player)
	lastFumble[player] = nil
	Heist.forget(heist, player)
	milestones.forget(player)
	badges.forget(player)
	asked[player] = nil
	if tradeOf[player] then
		trades.close(tradeOf[player])
		syncTrade(tradeOf[player], false)
	end
	local pad = plotOf[player] and world.bases:FindFirstChild(`Base{plotOf[player]}`)
	if pad then
		pad:Destroy()
	end
	plotOf[player] = nil
	social.leave(player)
	saves.release(player)
end)
