-- Simulator server: wires the framework to this game's Config. Server authority lives here;
-- clients only send intents through guarded remotes.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
-- An unpublished place file has no DataStores, and GetDataStore throws there, which stopped
-- the server before it built the world. Every store use is pcalled, so a stand-in whose calls
-- fail keeps live ops and leaderboards quiet and the game playable.
local function store(get: () -> any): any
	local ok, found = pcall(get)
	if ok then
		return found
	end
	local function unavailable()
		error("DataStores unavailable in an unpublished place", 2)
	end
	return {
		GetAsync = unavailable,
		SetAsync = unavailable,
		UpdateAsync = unavailable,
		GetSortedAsync = unavailable,
	}
end
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Simulator.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local ArtWorld = require(Framework.ArtWorld)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local DailySpin = require(Framework.DailySpin)
local Economy = require(Framework.Economy)
local Inventory = require(Framework.Inventory)
local Leaderboards = require(Framework.Leaderboards)
local LiveEvents = require(Framework.LiveEvents)
local LiveOps = require(Framework.LiveOps)
local MapKit = require(Framework.MapKit)
local Markers = require(Framework.Markers)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Multipliers = require(Framework.Multipliers)
local Odds = require(Framework.Odds)
local Onboarding = require(Framework.Onboarding)
local Quests = require(Framework.Quests)
local RandomPolicy = require(Framework.RandomPolicy)
local Rebirth = require(Framework.Rebirth)
local RateLimit = require(ReplicatedStorage.Simulator.RateLimit)
local Remote = require(Framework.Remote)
local Text = require(Framework.Text)
local EventEgg = require(ReplicatedStorage.Simulator.EventEgg)
local EventKites = require(ReplicatedStorage.Simulator.EventKites)
local EventQuests = require(ReplicatedStorage.Simulator.EventQuests)
local Gust = require(ReplicatedStorage.Simulator.Gust)
local RebirthPerks = require(ReplicatedStorage.Simulator.RebirthPerks)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local SkyJourney = require(ReplicatedStorage.Simulator.SkyJourney)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Social = require(Framework.Social)
local Trades = require(Framework.Trades)
local Validate = require(Framework.Validate)
local Workshop = require(ReplicatedStorage.Simulator.Workshop)
local Tour = require(ReplicatedStorage.Simulator.Tour)
local PerkTree = require(ReplicatedStorage.Simulator.PerkTree)
local World = require(script.World)
local Rush = require(script.Rush)
local Pinata = require(script.Pinata)
local Rings = require(script.Rings)
local SkyRings = require(ReplicatedStorage.Simulator.SkyRings)
local Tangle = require(script.Tangle)
local TangleDuel = require(ReplicatedStorage.Simulator.TangleDuel)
local Catch = require(script.Catch)
local CritterEgg = require(script.CritterEgg)
local Patchwork = require(script.Patchwork)
local SpawnPerks = require(script.SpawnPerks)
local Gifts = require(script.Gifts)
local SpawnBoards = require(script.SpawnBoards)
local Hurricane = require(script.Hurricane)
local WelcomeHold = require(script.WelcomeHold)
local ObbySession = require(script.ObbySession)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Rules.defaults(Config)
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#324)
			defaults.pendingTrades = {} -- Trades journal; finished on load (#583)
			defaults.cutscenes = {} -- server/Cutscenes: the ids this save has seen (#1215)
			return defaults
		end)(),
		migrations = Rules.migrations,
	}),
})

-- Balances replicate one way, through leaderstats values the client can read.
local hubBoards -- the hub leaderboards (#1210), built with the boards below; counts Breeze
local economy = Economy.new(Config.currencies, function(player, currency, balance, delta)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
	if hubBoards then
		hubBoards.earned(player, balance, delta)
	end
end)

local analytics = Analytics.new()
-- The spec's social block: friends in the server boost training, invites pay once per save.
-- The friend count it pays for goes out as the "Friends" attribute: the chip shows it (#1212).
local social = Social.new({
	social = Config.social,
	economy = economy,
	players = Players,
	data = saves.get,
	onFriends = function(player, count)
		if player.Parent and player:GetAttribute("Friends") ~= count then
			player:SetAttribute("Friends", count)
			analytics.custom(player, "FriendsInServer", count)
		end
	end,
})
-- With event critters (#981); those from an egg sold for Robux-bought currency are paid items.
local collection = Collectibles.new(EventEgg.collection(Config, function(currency)
	return Rules.isPaid(Config, currency)
end))
-- Rebirth milestone perks (#976): the effects a save's rebirth count holds, spec-driven.
local function perksOfData(data: any): any
	return RebirthPerks.forRebirths(Config, (data and data.rebirths) or 0)
end
-- The dailySpin perk adds free spins at the last play threshold, one more spin a day.
local function spinNeeds(data: any): { number }
	local needs = table.clone(Rules.SPIN.needs)
	for _ = 1, perksOfData(data).spins do
		table.insert(needs, needs[#needs])
	end
	return needs
end
-- +3 Pet Slots: the pass's slots per save, refreshed each second (ownership needs the player).
local passSlots: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local inventory = Inventory.new({
	collection = collection,
	capacity = Config.inventory.capacity,
	slots = function(data)
		return Rules.equipSlots(
			Config,
			perksOfData(data).slots,
			passSlots[data] or 0,
			Rules.indexSlots(Config, data)
		)
	end,
})
local zoneOf: { [Player]: string } = {}
local autoCarry: { [Player]: number } = {}
local train: (Player, any, number?, number?) -> ()
-- First minutes (#1213, shared/Tour): train, upgrade, hatch, equip, then the first zone; saved in
-- data.tour and skippable. Training is the guaranteed reward.
local onboarding = Onboarding.new({
	steps = Tour.steps(Config),
	nextGoal = Tour.nextGoal(Config),
	rewardSeconds = 9,
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			train(player, data)
		end
	end,
})

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- Breeze Rush (#846): scores the round's server-confirmed gains, crowns the winner, pushes
-- the board over RushSync; the client renders the countdown, board and winner card.
local rushSync = Instance.new("RemoteEvent")
rushSync.Name, rushSync.Parent = "RushSync", remotes
local rushPerkBoost = Rules.rushEvent(Config).perk.boost
local rush = Rush.new(Config, Rules, {
	save = function(player)
		return saves.get(player)
	end,
	players = function()
		return Players:GetPlayers()
	end,
	publish = function(player, payload)
		rushSync:FireClient(player, payload)
		-- The round's score is a Rush column in the player list while it runs (Persia,
		-- 2026-12-26: the standard leaderboard, not a card over the character).
		local stats = player:FindFirstChild("leaderstats")
		local column = stats and stats:FindFirstChild("Rush")
		if stats and payload.on and not column then
			column = Instance.new("IntValue")
			column.Name, column.Parent = "Rush", stats
		elseif column and not payload.on then
			column:Destroy()
			column = nil
		end
		if column then
			column.Value = if payload.mine then payload.mine.total else 0
		end
	end,
	aura = function(winner, expires)
		winner:SetAttribute("RushAura", expires) -- every client sees the crown (#846)
	end,
})
-- The Breeze Rush runs only in the main place: the dune place (#1017) has its own loop, and a
-- Rush round there would push RushSync and a leaderboard column into a world with no race.
local duneConfig = Rules.eventView(Config, "dune")
local inDune = duneConfig ~= nil and game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")
if not inDune then
	task.spawn(function()
		while true do
			rush.tick(os.time())
			task.wait(1)
		end
	end)
end

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340); each
-- join pushes the saved ones, so Effects and motion choices follow the player (#1146). Each
-- accepted change logs which setting players reach for (#1196).
local accessibility = Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	return event
end, function(player, key)
	analytics.custom(player, "SettingChanged", table.find(Accessibility.KEYS, key) or 0)
end)

-- A client intent: rate-limited and argument-checked before `handler` runs with live save data.
-- `schema` declares each argument (Remote.schema): a type string or a Validate check.
-- Every bucket is keyed by UserId and forgotten on PlayerRemoving, like each per-player
-- table at the end of this file, so a long server's buckets never outlive their players.
local remoteLimiters: { any } = {}
local function remote(name: string, schema: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	local limiter = RateLimit.new(5, 1 / Config.train.cooldown)
	table.insert(remoteLimiters, limiter)
	event.OnServerEvent:Connect(Remote.guard({
		checks = Remote.schema(schema),
		limiter = limiter,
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

-- Cutscenes (#1216): Cinema holds each player still and shielded through a beat it sends on
-- Cutscene; CutsceneDone (a skip, or a reduced-motion still ending) frees them early.
local cinema = require(script.Cinema).new({
	beats = require(ReplicatedStorage.Simulator.Cutscene),
	fire = (function()
		local event = Instance.new("RemoteEvent")
		event.Name, event.Parent = "Cutscene", remotes
		return function(player, id, anchor, length)
			event:FireClient(player, id, anchor, length)
		end
	end)(),
	root = function(player)
		return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	end,
	delay = task.delay,
	now = os.clock,
	log = analytics.custom,
})
remote("CutsceneDone", { "boolean" }, function(player, _, skipped)
	cinema.done(player, skipped)
end)
Players.PlayerRemoving:Connect(cinema.left)

local function spinDay(): number -- the server's UTC day, never the client's clock
	return os.time() // 86400
end

-- Product hooks that never yield: income is cached each second, the raid is set once built.
local incomeOf: { [Player]: number } = {}
local raidLive: any = nil
local tutorials: any = nil -- first-run guides, built after the product hooks
local defenceRun: any = nil -- DefenceServer.start's api; its joinRun serves Go's `entered`
local storm: any = nil -- MEGA HURRICANE (#888), once built
local spinActions = Rules.actions(Config, spinDay, {
	income = function(player)
		return incomeOf[player] or Rules.OFFLINE.trainsPerSecond
	end,
	raidOn = function()
		return raidLive ~= nil and raidLive.state(os.time()).phase == "on"
	end,
	-- Skip the Wait (#888): true once a storm takes it; false (no storm runs here, as in the
	-- AFK place) makes the handler refund instead.
	skipHurricane = function()
		if storm then
			storm.skip(os.time())
		end
		return storm ~= nil
	end,
	pay = function(player, data, currency, amount)
		local delta = { currency = currency, amount = amount, reason = "IAP" }
		return (economy:apply(player, data, delta))
	end,
})
do -- scoped: frees a top-level local register (Luau allows 200)
	local grantRevive = spinActions.raidRevive
	spinActions.raidRevive = function(player: Player?, data: any, product: any)
		if player and tutorials and not tutorials.done(player, "raid") then
			return spinActions.crate(player, data, { grant = { seconds = Rules.REVIVE_REFUND } })
		end
		local ok = grantRevive(player, data, product)
		if ok and player and raidLive and raidLive.state(os.time()).phase == "on" then
			task.defer(raidLive.revive, player) -- back on the deck, counted in the raid again
		end
		return ok
	end
end
-- The shared handler stays pure; the live SpinLeft attribute push is layered on here.
local grantSpin = spinActions.extraSpin
spinActions.extraSpin = function(player: Player?, data: any, _product: any)
	local ok = grantSpin(player, data, _product)
	if ok and player then
		player:SetAttribute("SpinLeft", DailySpin.left(data, spinDay(), spinNeeds(data)) or -1)
	end
	return ok
end
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
	actions = spinActions,
	-- Store analytics (#1184): the Robux spent on each granted product or bought pass.
	onPurchase = function(player, entry)
		analytics.custom(player, "Purchase", entry.price or 0)
		analytics.onboarding(player, "FirstPurchase")
	end,
})

-- One pass perk the player owns, summed (Rules.passPerk; pending id 0 passes never count).
local function perkOf(player: Player, key: string, value: any?): number
	return Rules.passPerk(Config, function(passId)
		return passes.owns(player, passId)
	end, key, value)
end

local function passBonus(player: Player): number
	return Rules.passBonus(Config, function(passId)
		return passes.owns(player, passId)
	end)
end

-- Paid random items (#93): restricted players can't hatch a paid egg, and anyone may buy a
-- chosen pet directly at its average cost through hatching. Rolls use the boosted odds that
-- the client's Odds UI shows (Luck attribute).
local policy = RandomPolicy.new(function(player)
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end)
local eggIsPaid = Rules.isPaid(Config, Config.egg.currency)
local function luck(player: Player): number
	return Rules.luck(Config, function(passId)
		return passes.owns(player, passId)
	end) + perksOfData(saves.get(player)).eggLuck + PerkTree.bonus(
		Config,
		saves.get(player),
		"luck"
	)
end

-- Live ops: the egg-sized daily streak pays on a ClaimStreak tap (StreakSync out) and
-- LiveConfig events join Gust Hour and the weekend in the `event` source.
local multipliers: { [string]: { number } } = {}

-- Daily challenges and weekly quests (#849): the server refreshes picks per period, owns
-- every progress number, and pays a claim once; the client only shows and asks.
local questSync = Instance.new("RemoteEvent")
questSync.Name = "QuestSync"
questSync.Parent = remotes
local questsDirty: { [Player]: boolean } = {}

-- Sky Journey (#852 lane E): the quest kinds also earn journey points; JourneySync sends the
-- save's { points, claimed } on join and, batched, on the once-a-second tick.
local journeySync = Instance.new("RemoteEvent")
journeySync.Name, journeySync.Parent = "JourneySync", remotes
local journeyDirty: { [Player]: boolean } = {}

-- The Tempest questline (#981): the spec's event.quests steps count the same confirmed
-- progress hooks (any kind works — raid shields/raidWin already route here, world lanes
-- call ctx.progress for glideChunk/beacons). EventQuestSync sends the slate on join and,
-- batched, on the once-a-second tick.
local eventQuestSync = Instance.new("RemoteEvent")
eventQuestSync.Name, eventQuestSync.Parent = "EventQuestSync", remotes
local eventQuestsDirty: { [Player]: boolean } = {}

local function questProgress(player: Player, data: any, kind: string, amount: number)
	if data.quests then -- nil until refresh, or when the spec has no quests block
		Quests.progress(data, kind, amount)
		questsDirty[player] = true
	end
	if Config.journey and SkyJourney.earn(Config.journey, data, kind, amount) > 0 then
		journeyDirty[player] = true
	end
	if EventQuests.progress(Config, data, kind, amount) > 0 then
		eventQuestsDirty[player] = true
	end
end

-- Static earned through the economy also feeds the questline's earnEvent steps —
-- earned currency only: questline, daily and journey payouts don't re-count as earnings.
local EARN_EVENT_PAYOUT = { Event = true, Quest = true, Journey = true, IAP = true }
local applyEconomy = economy.apply
economy.apply = function(self, player, data, grant)
	local currency = Config.event and Config.event.currency
	-- Double Static (`eventCurrency`): every earned event-currency grant, never a purchase.
	if
		grant
		and typeof(player) == "Instance"
		and grant.currency == currency
		and (grant.amount or 0) > 0
		and grant.reason ~= "IAP"
	then
		grant = table.clone(grant)
		grant.amount = Rules.eventEarn(grant.amount, perkOf(player :: any, "eventCurrency"))
	end
	if
		grant
		and grant.currency == currency
		and (grant.amount or 0) > 0
		and not EARN_EVENT_PAYOUT[grant.reason]
	then
		if EventQuests.progress(Config, data, "earnEvent", grant.amount) > 0 then
			eventQuestsDirty[player] = true
		end
	end
	return applyEconomy(self, player, data, grant)
end

-- A claimed boost's seconds left; the spec names what it speeds up ("breeze" train gain,
-- "luck" hatch odds), worth the template's standard event +1 while it lasts.
local function boostLeft(data: any, name: string): number
	local at = data.questBoosts and data.questBoosts[name]
	return if at then math.max(0, at - os.time()) else 0
end

local live = LiveOps.start({
	config = Config.liveops,
	saves = saves,
	economy = economy,
	multipliers = multipliers,
	store = store(function()
		return DataStoreService:GetDataStore(LiveOps.STORE)
	end),
	analytics = analytics,
	-- The streak gift (#888): day 7 adds the gift-only Mythic kite critter, once a save; a full
	-- inventory unmarks it, so the next claim tries again.
	claimed = function(player, data, streak)
		local pet = Rules.grantStreakGift(Config, inventory, data, streak)
		if pet then -- the remotes are made further down, so look them up by name
			(remotes:FindFirstChild("InventorySync") :: any):FireClient(player, data.inventory)
			require(script.RarePulls).announce({
				remote = remotes:FindFirstChild("RewardToast"),
				rarities = Config.collection.rarities,
				analytics = analytics,
			}, player, Rules.hatchToast(Config, player.DisplayName, pet))
		end
	end,
}, remotes)

-- One Train tap's gain for this player now, with every multiplier source.
local function gainOf(player: Player, data: any, combo: number?): number
	local stack =
		Rules.stack(Config, data, Rules.petBonuses(Config, inventory, data), passBonus(player))
	stack.combo = { Rules.comboBonus(combo) }
	stack.event = Rules.eventBonuses(LiveEvents, os.time()) -- Gust Hour x2, weekends +50%
	local liveBonuses: { number } = multipliers.event or {}
	table.move(liveBonuses, 1, #liveBonuses, #stack.event + 1, stack.event)
	if Rules.rushPerk(data, os.time()) then
		table.insert(stack.event, rushPerkBoost) -- the Breeze Rush winner's aura (#846)
	end
	if boostLeft(data, "breeze") > 0 then
		table.insert(stack.event, 1) -- a claimed quest boost (#849)
	end
	if Rules.boostLeft(data, "breeze", os.time()) > 0 then
		table.insert(stack.event, 1) -- the 2× Breeze 15m product
	end
	stack.friend = { social.bonus(player) }
	if storm and storm.bonus() > 0 then
		table.insert(stack.event, storm.bonus()) -- x5 Breeze while a MEGA HURRICANE runs (#888)
	end
	return Rules.trainGain(Config, zoneOf[player] or Config.zones[1].id, Multipliers.total(stack))
end

-- A hop to another place in the experience. TeleportAsync takes a list of players, and a
-- refused or failed hop must never break the remote or prompt that asked for it: Teleport
-- retries with a doubling wait, then the Hooks "nudge" tells the player it fell short.
-- `hooks` is made here, ahead of the AFK and dune early returns: every place's hops home
-- ride the same path, so the remote has to exist in each of them (#1756).
local hooks = Instance.new("RemoteEvent") -- join toast: offline earnings, AFK claims
hooks.Name, hooks.Parent = "Hooks", remotes

local teleport = require(script.Teleport).new({
	service = game:GetService("TeleportService"),
	wait = task.wait,
	warn = warn,
	notice = function(player, text, seconds)
		hooks:FireClient(player, "nudge", seconds, text)
	end,
})

-- Kite Rush AFK (#972): when spec publish.afkPlaceId names this place, it runs the calm
-- island instead — the main game's remotes, world and tick loop all stay off.
if Config.publish and (Config.publish :: any).afkPlaceId == game.PlaceId then
	local afk = require(script.Afk).start({
		config = Config,
		rules = Rules,
		mapKit = MapKit,
		rbx = {
			Instance = Instance,
			Vector3 = Vector3,
			CFrame = CFrame,
			UDim2 = UDim2,
			Color3 = Color3,
			Enum = Enum,
		},
		workspace = workspace,
		players = Players,
		saves = saves,
		economy = economy,
		dailySpin = DailySpin,
		spinDay = spinDay,
		random = math.random,
		-- The trickle's "best zone and multiplier": the stack without combo/friend boosts,
		-- which read live session state the island doesn't have.
		gain = function(player, data)
			local stack = Rules.stack(
				Config,
				data,
				Rules.petBonuses(Config, inventory, data),
				passBonus(player)
			)
			stack.event = Rules.eventBonuses(LiveEvents, os.time())
			return Rules.trainGain(Config, Rules.bestZone(Config, data), Multipliers.total(stack))
		end,
		remote = remote,
		event = function(name)
			local event = Instance.new("RemoteEvent")
			event.Name, event.Parent = name, remotes
			return event
		end,
		teleport = teleport,
		analytics = analytics,
		sky = function()
			World.sky(Config, MapKit, {
				Instance = Instance,
				Vector3 = Vector3,
				CFrame = CFrame,
				UDim2 = UDim2,
				Color3 = Color3,
				Enum = Enum,
			}, game:GetService("Lighting"), workspace.Terrain)
		end,
	})
	task.spawn(function()
		while true do
			task.wait(1)
			afk.tick()
		end
	end)
	return
end

-- Cosmic Static (#981): flat, never Breeze-scaled, and only while the event runs; the economy
-- wrapper above adds Double Static and feeds the questline's earnEvent steps.
local function payStatic(player: Player, data: any, kind: string, times: number)
	local amount = Rules.eventStatic(Config, kind, os.time(), game.PlaceId) * times
	if amount > 0 then
		local currency = (Config :: any).event.currency
		economy:apply(player, data, { currency = currency, amount = amount, reason = "Gameplay" })
	end
end

-- The Spice-Breeze Awakening (#1017): when publish.eventPlaceIds.dune names this place (read
-- untyped: the CI stub Config lacks it), it runs The Endless Dune-Cloud instead. The hub's map
-- is dropped; the main game's remotes, world and tick loop stay off.
if inDune then
	for _, child in workspace:GetChildren() do
		if child:IsA("Model") and string.find(child.Name, "Map$") then
			child:Destroy()
		end
	end
	local dune = require(script.Dune).start({
		config = duneConfig,
		rules = Rules,
		rbx = { -- every engine global the dune server and world build use (DunePlace.spec)
			Instance = Instance,
			Vector3 = Vector3,
			Vector2 = Vector2,
			CFrame = CFrame,
			Color3 = Color3,
			ColorSequence = ColorSequence,
			NumberSequence = NumberSequence,
			NumberSequenceKeypoint = NumberSequenceKeypoint,
			NumberRange = NumberRange,
			UDim2 = UDim2,
			Enum = Enum,
		},
		workspace = workspace,
		terrain = workspace.Terrain,
		lighting = game:GetService("Lighting"),
		players = Players,
		saves = saves,
		economy = economy,
		eventKites = EventKites,
		eventQuests = EventQuests,
		critterEgg = CritterEgg,
		eventEgg = EventEgg,
		inventory = inventory,
		random = math.random,
		-- Spice is never sold, so this stays open; the gate is kept for a paid currency.
		restricted = function(player)
			return Rules.isPaid(Config, duneConfig.event.currency) and policy.restricted(player)
		end,
		remote = remote,
		-- Reuse a remote the shared setup made (EventQuestSync): one instance per name.
		event = function(name)
			local event = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
			event.Name, event.Parent = name, remotes
			return event
		end,
		cutscene = cinema.play, -- the Mega-Wurm's breach (#1216)
		teleport = teleport,
		clock = os.clock,
		serverNow = function()
			return workspace:GetServerTimeNow()
		end,
		placeId = game.PlaceId,
		spawn = task.spawn,
		wurmPath = require(ReplicatedStorage.Simulator.WurmPath),
		-- Own Breeze income: the AFK island's best-zone stack (Gust Hour and weekend boosts
		-- included, as the island's) at the offline trickle rate. May yield on a pass lookup.
		income = function(player, data)
			local stack = Rules.stack(Config, data, inventory:bonuses(data), passBonus(player))
			stack.event = Rules.eventBonuses(LiveEvents, os.time())
			local gain =
				Rules.trainGain(Config, Rules.bestZone(Config, data), Multipliers.total(stack))
			return gain * Rules.OFFLINE.trainsPerSecond
		end,
		-- The saved settings reach the dune client too: sound, reduced motion, Lite (#1164).
		push = accessibility.push,
	})
	task.spawn(function()
		while true do
			task.wait(0.1) -- ring passes need a quick look; thermals ride along
			dune.poll()
		end
	end)
	dune.egg.run(Players, saves.get, function() -- the egg stands across the spawn from the NPC
		return CFrame.new(-14, 0, 14)
	end)
	return
end

function train(player: Player, data: any, combo: number?, taps: number?)
	local gain = gainOf(player, data, combo) * (taps or 1)
	economy:apply(
		player,
		data,
		{ currency = Config.train.currency, amount = gain, reason = "Gameplay" }
	)
	rush.earned(player, gain, os.time())
	payStatic(player, data, "perTap", taps or 1)
	questProgress(player, data, "train", 1)
	questProgress(player, data, "earn", gain)
	analytics.onboarding(player, "FirstCollect")
	require(script.Funnel).step(analytics, player, data, "FunnelTrained")
	onboarding.rewarded(player)
end

local combos: { [Player]: { level: number, at: number } } = {}
-- A hands-on Train: a tap, or a Gust Riding pull worth `taps` of them.
local function tapTrain(player: Player, data: any, taps: number?)
	local now, last = os.clock(), combos[player]
	local level = Rules.combo(last and last.level, last and last.at, now)
	combos[player] = { level = level, at = now }
	player:SetAttribute("Combo", level)
	if hubBoards then -- Best Combo: the streak on the server's clock
		hubBoards.tapped(player, data, now)
	end
	train(player, data, level, taps)
	onboarding.did(player, "Train")
end
remote("Train", {}, function(player, data)
	tapTrain(player, data)
end)

-- Server -> client copy of the Kite Workshop's parts and crafted kites (#852).
local workshopSync = Instance.new("RemoteEvent")
workshopSync.Name, workshopSync.Parent = "WorkshopSync", remotes

local partWeights = {} -- a Workshop part drops as often as its rarity hatches
for _, rarity in Config.collection.rarities do
	partWeights[rarity.name] = rarity.weight
end

-- A Perfect Pull or a finished Sky Rings run may drop a Workshop part (spec workshop.dropChance).
local function dropPart(player: Player, data: any)
	local part = Config.workshop
		and Workshop.drop(Config.workshop, partWeights, math.random(), math.random())
	if part then -- a rare one may come shiny, counted apart as its id plus Workshop.SHINY
		local shiny = Workshop.isShiny(Config.workshop, part, math.random())
		local id = if shiny then part.id .. Workshop.SHINY else part.id
		data.parts[id] = (data.parts[id] or 0) + 1
		workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
	end
end

-- Gust Riding (#852, spec train.gust): hold to pull the string, release as a gust passes. The
-- seed is published so clients draw the same gusts; pulls are judged on the server's clock.
local pulls: { [Player]: Gust.State } = {}
if Config.train.gust then
	local seed = Random.new():NextInteger(1, 1000000)
	workspace:SetAttribute("GustSeed", seed)
	remote("PullStart", {}, function(player)
		pulls[player] = pulls[player] or Gust.new()
		Gust.hold(pulls[player], workspace:GetServerTimeNow())
	end)
	remote("PullRelease", {}, function(player, data)
		local pull = Gust.release(pulls[player] or Gust.new(), workspace:GetServerTimeNow(), seed)
		if pull.pays then
			player:SetAttribute("GustCombo", pull.combo)
			player:SetAttribute("GustMult", pull.mult) -- the client's Perfect burst reads this
			tapTrain(player, data, pull.mult)
		end
		if pull.perfect then
			dropPart(player, data)
		end
	end)
end

-- The welcome-back card (#1187): the away pay held for a claim, then paid once.
local welcome = WelcomeHold.start({
	rules = require(ReplicatedStorage.Simulator.WelcomeBack),
	config = Config,
	offline = Rules.OFFLINE,
	hooks = hooks,
	remote = remote,
	data = saves.get,
	economy = economy,
	owns = passes.owns,
	analytics = analytics,
	quest = questProgress,
	delay = task.delay,
})

local afkPad: any = nil -- the AFK Cloud's pad, once the procedural world builds it (#888)
local skyZones: any = nil -- the generated zones' islands (server/ZoneWorld, #1756), likewise

-- Auto Train pass: the server trains for owners once per second.
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("Luck", luck(player))
			local saved = saves.get(player)
			if saved then -- lastSeen for offline earnings; the rest for the goal rail (display)
				saved.lastSeen = if welcome.held(player) then saved.lastSeen else os.time()
				player:SetAttribute("Rebirths", saved.rebirths)
				player:SetAttribute("Upgrade", saved.upgrade)
				for _, node in PerkTree.nodes(Config) do -- the perk tree's levels (#1179), for display
					player:SetAttribute(`Perk_{node.id}`, PerkTree.level(saved, node))
				end
				for _, egg in Rules.eggs(Config) do -- each egg's own pity meter
					player:SetAttribute(`EggPity_{egg.id}`, Rules.pityLeft(saved, Config, egg.id))
					-- What a tap pays now: the shop card's price and affordability (#888)
					player:SetAttribute(`EggCost_{egg.id}`, Rules.eggCost(Config, egg, saved))
				end
				Quests.progress(saved, "playMinutes", 1 / 60)
				if Config.journey then -- counted every second; synced with the next batch
					SkyJourney.earn(Config.journey, saved, "playMinutes", 1 / 60)
				end
				if journeyDirty[player] then
					journeyDirty[player] = nil
					journeySync:FireClient(player, saved.journey)
				end
				if questsDirty[player] then
					questsDirty[player] = nil
					questSync:FireClient(player, saved.quests)
				end
				if eventQuestsDirty[player] then
					eventQuestsDirty[player] = nil
					eventQuestSync:FireClient(player, EventQuests.state(Config, saved))
				end
				local day, last = spinDay(), combos[player]
				if Rules.spinActive(last and last.at, os.clock()) then
					DailySpin.play(saved, day, 1)
				end
				player:SetAttribute("SpinLeft", DailySpin.left(saved, day, spinNeeds(saved)) or -1)
				-- Milestone perks (#976): auto-train taps at half speed; the rest are
				-- attributes the HUD cards read.
				local held = perksOfData(saved)
				player:SetAttribute(
					"KiteTrail",
					held.kiteTrail and 1 + (saved.rebirths or 0) // 10 or 0
				)
				player:SetAttribute(
					"RebirthTitle",
					RebirthPerks.title(Config, saved.rebirths) or ""
				)
				player:SetAttribute("CosmicRebirth", held.cosmic)
				-- 2026-12-26 passes: the HUD's equip total, Fast Hatch reveal, Rainbow Trail.
				passSlots[saved] = perkOf(player, "slots")
				local perTap = gainOf(player, saved)
				incomeOf[player] = perTap * Rules.OFFLINE.trainsPerSecond
				player:SetAttribute("PerTap", perTap) -- the Train button's per-tap line
				player:SetAttribute("BoostBreeze", Rules.boostLeft(saved, "breeze", os.time()))
				player:SetAttribute("BoostLuck", Rules.boostLeft(saved, "luck", os.time()))
				if Rules.spawnPerks(Config) then -- spawn perks (#888): the HUD's orb and potion
					player:SetAttribute("SpawnOrb", Rules.orbLeft(Config, saved, os.time()))
					player:SetAttribute("PotionPrice", Rules.potionPrice(Config, saved))
				end
				player:SetAttribute(
					"EquipSlots",
					Rules.equipSlots(
						Config,
						held.slots,
						passSlots[saved],
						Rules.indexSlots(Config, saved)
					)
				)
				player:SetAttribute("FastHatch", perkOf(player, "fastHatch") > 0)
				player:SetAttribute("ZoneWarp", perkOf(player, "warp") > 0)
				player:SetAttribute("AutoHatch", perkOf(player, "autoHatch") > 0)
				player:SetAttribute("RainbowTrail", perkOf(player, "cosmetic", "rainbowTrail") > 0)
				autoCarry[player] = (autoCarry[player] or 0) + (held.autoTrain and 0.5 or 0)
				while autoCarry[player] >= 1 do
					autoCarry[player] -= 1
					train(player, saved)
				end
				-- AFK Cloud (#888): standing on the pad banks the pot and ticks the gift
				-- clock; leaving drains the pot to the wallet. No input is faked, so the
				-- idle kick still stands (the pot then waits in the save for join).
				local char = player.Character
				local rootPart = char and char:FindFirstChild("HumanoidRootPart")
				if afkPad and rootPart and Rules.onAfk((rootPart :: any).Position, afkPad) then
					if Rules.afkSecond(saved) then
						local gift = math.floor(Rules.AFK.gift * gainOf(player, saved))
						hooks:FireClient(player, "gift", gift)
					end
					player:SetAttribute("OnAfk", true)
					player:SetAttribute("AfkGift", math.ceil(saved.afk.giftIn))
					player:SetAttribute("AfkPot", math.floor(saved.afk.pot * gainOf(player, saved)))
				elseif player:GetAttribute("OnAfk") then
					player:SetAttribute("OnAfk", false)
					local paid = math.floor(Rules.afkClaim(saved) * gainOf(player, saved))
					if
						paid > 0
						and economy:apply(
							player,
							saved,
							{ currency = Config.train.currency, amount = paid, reason = "Afk" }
						)
					then
						questProgress(player, saved, "earn", paid)
						hooks:FireClient(player, "afk", paid)
					end
				end
				for _, zone in Config.zones do
					player:SetAttribute(`Zone_{zone.id}`, Rules.isUnlocked(Config, saved, zone.id))
				end
				if skyZones then -- generated zones (#1756): built and flagged near the farthest
					local far = Rules.farthest(Config, saved)
					skyZones.ensure(far)
					-- the map's window; flags that leave it are cleared, so they stay bounded
					require(ReplicatedStorage.Simulator.ZoneMap).setFlags(
						Config,
						player,
						skyZones.gen.id,
						far
					)
				end
				require(script.Unlocks).check(player, saved) -- achievements (#1201)
			end
			local barred = eggIsPaid and policy.restricted(player)
			if barred and player:GetAttribute("EggRestricted") ~= true then -- once a session (#1208)
				analytics.custom(player, "PaidRandomRestricted", 1)
			end
			player:SetAttribute("EggRestricted", barred)
			-- The wheel hides its Robux Extra Spin from restricted players (#1566).
			player:SetAttribute(
				"SpinRestricted",
				Rules.spinIsPaid(Config) and policy.restricted(player)
			)
			onboarding.tick(player)
			local data = saves.get(player)
			if data then -- catch the tour up on steps done another way, then save where it is
				for _, id in Tour.reached(Config, data, #inventory:equipped(data)) do
					onboarding.did(player, id)
				end
				data.tour = onboarding.progress(player)
			end
			onboarding.publish(player)
			-- autoTrain: true taps once a second; a number taps that many times (Turbo Clicker);
			-- owned passes stack.
			for _, pass in Config.monetization.passes do
				local taps = pass.perk.autoTrain
				if data and taps and pass.id ~= 0 and passes.owns(player, pass.id) then
					for _ = 1, if taps == true then 1 else math.floor(taps) do
						train(player, data)
					end
				end
			end
		end
	end
end)

-- Server -> client copy of the inventory for the pets panel (read-only on the client).
local inventorySync = Instance.new("RemoteEvent")
inventorySync.Name = "InventorySync"
inventorySync.Parent = remotes

local rewardToast = Instance.new("RemoteEvent")
rewardToast.Name = "RewardToast"
rewardToast.Parent = remotes

local fumble = Instance.new("RemoteEvent")
fumble.Name = "EggFumble"
fumble.Parent = remotes
local lastFumble: { [Player]: number } = {}

local rng = Random.new()
local trades: any -- pet trading (below); a hatch never lets go of a pet in an open trade
-- Per-zone eggs (#793): each egg rolls its own pets, with its own pity pool (none when the egg
-- has nothing rarer than its commonest pets to promise).
local eggs = {}
for _, egg in Rules.eggs(Config) do
	local pity = Rules.pityPool(Config, egg.id)
	eggs[egg.id] = {
		egg = egg,
		pool = Collectibles.new(Rules.eggPool(Config, egg.id)),
		pity = if #pity.rarities > 0 then Collectibles.new(pity) else nil,
	}
end
-- `stormLuck` (#888): a free storm-egg hatch with that much extra luck.
local function buy(
	player: Player,
	data: any,
	restricted: boolean,
	choice: string?,
	eggId: string,
	stormLuck: number?
): boolean
	local hatcher = eggs[eggId]
	if not hatcher or not Rules.isUnlocked(Config, data, eggId) then
		return false -- an egg sells only in a zone the player owns
	end
	local boost = luck(player) -- lookups may yield: finish them before spending
	boost += if boostLeft(data, "luck") > 0 then 1 else 0 -- a claimed quest boost (#849)
	boost += if Rules.boostLeft(data, "luck", os.time()) > 0 then 1 else 0 -- 2× Luck 15m
	boost += stormLuck or 0
	local rolled: any = nil -- the egg roll's pet; nil for a chosen pet bought outright
	local id, cost = RandomPolicy.purchase(
		restricted,
		hatcher.pool,
		-- A chosen pet's direct price stays on the egg's full cost; only a roll is ever cheap.
		if stormLuck then 0 else Rules.rollCost(Config, hatcher.egg, data, choice),
		choice,
		function()
			local pity = hatcher.pity
			local due = Rules.pityLeft(data, Config, eggId) == 1
			local pool = if pity and due then pity else hatcher.pool
			rolled = Odds.roll(pool, boost, function()
				return rng:NextNumber()
			end)
			return rolled.id
		end
	)
	local hatched, why
	local zonesBefore = Rules.indexZones(Config, data) -- Critter Index funnel (#1177)
	if id then
		hatched, why = Rules.hatch(
			Config,
			economy,
			inventory,
			player,
			data,
			function()
				return id
			end,
			cost,
			function(uid)
				return trades.escrowed(player, uid) -- a pet in an open trade is never let go
			end
		)
	end
	inventorySync:FireClient(player, data.inventory)
	if not hatched and Rules.fumbles(why, lastFumble[player], os.clock()) then
		lastFumble[player] = os.clock()
		fumble:FireClient(player) -- funny fail: the egg wobbles and bonks, nothing is spent
	elseif hatched then
		if rolled then -- a chosen pet bought outright is not a roll: pity only counts rolls
			Rules.afterRoll(Config, data, rolled.rarity, eggId)
			-- Display: each egg roll tags "<egg>:<count>", and the Goals board stamps that egg.
			player:SetAttribute("HatchedEgg", `{eggId}:{data.hatched or 0}`)
		end
		-- Social proof: every client's banner hears about a pull rarer than the commonest.
		require(script.RarePulls).announce(
			{ remote = rewardToast, rarities = Config.collection.rarities, analytics = analytics },
			player,
			Rules.hatchToast(Config, player.DisplayName, id)
		)
		moments.mark("hatch", id, player)
		questProgress(player, data, "hatch", 1)
		onboarding.did(player, "HatchEgg")
		require(script.Funnel).step(analytics, player, data, "FunnelHatched")
		local zones = Rules.indexZones(Config, data)
		if zones > zonesBefore then -- this hatch filled a zone page of the Critter Index
			analytics.custom(player, "IndexZoneComplete", zones)
		end
	end
	return hatched ~= nil
end

-- Free daily spin: spent once a day on the server (DailySpin marks it used before paying).
local spinResult = Instance.new("RemoteEvent")
spinResult.Name, spinResult.Parent = "SpinResult", remotes
remote("Spin", {}, function(player, data)
	-- A bought spin is a paid random item (#1566): restricted players get a fixed prize. The
	-- lookup may yield, so it runs before the spin is spent.
	local fixed = Rules.spinIsPaid(Config) and policy.restricted(player)
	local extras = DailySpin.extra(data, spinDay())
	local prize = DailySpin.spin(data, spinDay(), spinNeeds(data), Rules.SPIN.prizes, function()
		return rng:NextNumber()
	end, fixed)
	if prize and fixed and DailySpin.extra(data, spinDay()) < extras then
		analytics.custom(player, "SpinFixed", 1) -- a bought spin paid out without a roll
	end
	if prize then
		local amount = prize.amount * gainOf(player, data, nil)
		economy:apply(
			player,
			data,
			{ currency = Config.train.currency, amount = amount, reason = "Gameplay" }
		)
		player:SetAttribute("SpinLeft", DailySpin.left(data, spinDay(), spinNeeds(data)) or -1)
		rush.earned(player, amount, os.time())
		spinResult:FireClient(player, prize.name, amount)
		analytics.custom(player, "SpinWon", table.find(Rules.SPIN.prizes, prize) or 0) -- prize tier
	end
end)

local eggIds = {}
for id in eggs do
	table.insert(eggIds, id)
end
-- Hatches wait Rules.hatchCooldown; Fast Hatch halves it and lets a tap hatch three.
local lastHatch: { [Player]: number } = {}
local eggEnum = `enum({table.concat(eggIds, "|")})`
local function hatchTap(player: Player, data: any, eggId: string, triple: boolean?)
	local fast, now = perkOf(player, "fastHatch") > 0, os.clock()
	if now - (lastHatch[player] or -math.huge) < Rules.hatchCooldown(fast) then
		return
	end
	lastHatch[player] = now
	for _ = 1, Rules.hatchCount(triple, fast, perkOf(player, "tripleHatch") > 0) do
		buy(player, data, eggIsPaid and policy.restricted(player), nil, eggId)
	end
end
remote("HatchEgg", { eggEnum, "boolean?" }, hatchTap)
-- The hatch reveal's funnel (#1140): each client reveal reports once whether it was skipped.
-- Analytics only, nothing granted; counted only within HatchReveal.SEEN s of their last hatch.
do -- scoped: no new top-level locals (Luau allows 200)
	local HatchReveal = require(ReplicatedStorage.Simulator.HatchReveal)
	remote("HatchSeen", { "boolean" }, function(player, _, skipped)
		if os.clock() - (lastHatch[player] or -math.huge) <= HatchReveal.SEEN then
			if skipped then
				analytics.custom(player, "HatchRevealSkipped", 1)
			else
				analytics.custom(player, "HatchRevealWatched", 1)
			end
		end
	end)
end
-- Auto Hatch pass: AutoHatch(true, egg) keeps hatching that egg every hatch cooldown, from
-- anywhere, while it is in an unlocked zone and affordable (Rules.autoHatch); hatchTap keeps
-- each player to their own cooldown, and the loop never runs faster than the shortest one.
local autoEgg: { [Player]: string } = {}
remote("AutoHatch", { "boolean", `{eggEnum}?` }, function(player, data, on, eggId)
	local owned = perkOf(player, "autoHatch") > 0
	local ok = on and eggId and owned and Rules.isUnlocked(Config, data, eggId)
	autoEgg[player] = if ok then eggId else nil
	player:SetAttribute("AutoHatching", autoEgg[player] ~= nil)
end)
task.spawn(function()
	while true do
		task.wait(Rules.hatchCooldown(true))
		for player, eggId in autoEgg do
			local data = saves.get(player)
			local owned, fast = perkOf(player, "autoHatch") > 0, perkOf(player, "fastHatch") > 0
			local since = os.clock() - (lastHatch[player] or -math.huge)
			local verdict = if data
				then Rules.autoHatch(Config, data, eggId, owned, since, fast)
				else "stop"
			if verdict == "hatch" and data then
				hatchTap(player, data, eggId)
			elseif verdict == "stop" then
				autoEgg[player] = nil
				player:SetAttribute("AutoHatching", false)
			end
		end
	end
end)
local petIds = {}
for _, pet in Config.collection.collectibles do
	table.insert(petIds, pet.id)
end
remote("BuyPet", { `enum({table.concat(petIds, "|")})` }, function(player, data, choice)
	buy(player, data, true, choice, Rules.pet(Config, choice).zone or Config.zones[1].id)
end)

-- Redeem codes (#843): the Codes row invokes this RemoteFunction; attempts are
-- rate-limited even when they fail, Rules.redeem decides, the server grants.
do -- scoped: frees top-level locals (Luau allows 200)
	local redeemCode = Instance.new("RemoteFunction")
	redeemCode.Name, redeemCode.Parent = "RedeemCode", remotes
	local codeLimit = RateLimit.new(Rules.CODE_ATTEMPTS, 1 / Rules.CODE_WINDOW)
	table.insert(remoteLimiters, codeLimit)
	local codeText = Text.new()
	redeemCode.OnServerInvoke = function(player, input)
		local data = saves.get(player)
		if not data or not codeLimit:allow(player.UserId) then
			return { ok = false, kind = "slow", message = "Slow down — try again soon." }
		end
		-- A RemoteFunction's argument has no Remote.schema; bound it before Rules.redeem and the
		-- chat filter see it (CodeDesk.MAX_LEN is a typed code's longest form).
		if
			type(input) ~= "string"
			or #input > require(ReplicatedStorage.Simulator.CodeDesk).MAX_LEN
		then
			return { ok = false, kind = "unknown", message = "That code doesn't work here." }
		end
		local result = Rules.redeem(Config, data, input, os.time())
		local reward = result.reward
		if result.ok and reward.currency then
			economy:apply(
				player,
				data,
				{ currency = reward.currency, amount = reward.amount, reason = "Code" }
			)
			local balance = economy:balance(data, reward.currency)
			analytics.economy(player, "Source", reward.currency, reward.amount, balance, "Code")
		elseif result.ok then
			inventory:add(data, reward.pet)
			inventorySync:FireClient(player, data.inventory)
		end
		local shown = nil
		if result.ok then
			analytics.custom(player, "CodeRedeemed", 1)
			-- The reply echoes the typed code back to its typist, so it is filtered for them.
			local text, filtered = codeText.forUser(tostring(input), player.UserId, player.UserId)
			if filtered and text ~= "" then
				result.message, shown = `{text} accepted!`, text
			end
		else
			analytics.custom(player, "CodeRejected", 1)
		end
		-- `kind` and the filtered `code` are what the Codes panel reads (CodeDesk.verdict, #1211).
		return {
			ok = result.ok,
			message = result.message,
			kind = result.kind,
			code = shown,
			reward = reward,
		}
	end
end
-- The Codes panel's funnel (#1211): opened, and the group card's join prompt.
remote("CodesFunnel", { "enum(open|join)" }, function(player, _, step)
	if step == "join" then
		analytics.custom(player, "GroupJoinPrompted", 1)
	else
		analytics.custom(player, "CodesOpened", 1)
	end
end)
local groupReward: any = nil -- the group card (#1211): ClaimGroupReward pays members once
do
	local CodeDesk = require(ReplicatedStorage.Simulator.CodeDesk)
	local spec = Config.social and (Config.social :: any).groupReward
	local owner = if game.CreatorType == Enum.CreatorType.Group then "Group" else "User"
	local groupId = CodeDesk.groupId(spec, owner, game.CreatorId)
	if groupId then
		groupReward = require(script.GroupReward).mount({
			spec = spec,
			groupId = groupId,
			desk = CodeDesk,
			remotes = remotes,
			Instance = Instance,
			groups = game:GetService("GroupService"),
			data = saves.get,
			economy = economy,
			analytics = analytics,
			RateLimit = RateLimit,
			wait = task.wait,
		})
		table.insert(remoteLimiters, groupReward.limiter)
	end
end

-- Kite Workshop (#852): CraftKite names one part id per slot (a shiny one's with its mark), in
-- Workshop.SLOTS order; Workshop.craft checks ownership and spends the parts, then the save's
-- copy is sent back.
if Config.workshop then
	local ids, shiny = {}, (Config.workshop :: any).shiny -- optional: the template default has none
	for _, part in Config.workshop.parts do
		table.insert(ids, part.id)
		if shiny and table.find(shiny.rarities, part.rarity) then
			table.insert(ids, part.id .. Workshop.SHINY)
		end
	end
	local part = `enum({table.concat(ids, "|")})`
	remote("CraftKite", { part, part, part, part }, function(player, data, ...)
		local pick = {}
		for index, slot in Workshop.SLOTS do
			pick[slot] = select(index, ...)
		end
		if Workshop.craft(Config.workshop, data, pick) then
			workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
		end
	end)
	-- FlyKite flies one crafted kite; its bonus joins the gain stack as the `kite` source.
	remote("FlyKite", { "integer(1,1000)" }, function(player, data, index)
		if Workshop.fly(data, index) then
			workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
		end
	end)
end

-- Pets from a paid egg are paid items (#93): they trade only where PolicyService allows it
-- for both players, and so do paid event critters, item by item in Trades (#1566). A failed
-- lookup counts as not allowed and is retried next time.
local paidTrading: { [Player]: boolean } = {}
local function tradingAllowed(player: Player): boolean
	if paidTrading[player] == nil then
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if not ok then
			return false
		end
		paidTrading[player] = info.IsPaidItemTradingAllowed == true
	end
	return paidTrading[player]
end
-- Pet trading: two players tap Trade near each other, offer up to Rules.TRADE.size unequipped
-- pets, then both confirm. Trades re-checks ownership and fairness at the swap (no dupes).
trades = Trades.new({
	inventory = inventory,
	paidTradingAllowed = tradingAllowed,
	getData = saves.get,
	-- Trade journal (#583): the swap waits until both saves hold its record.
	persist = function(a, b)
		for _, player in { a, b } do
			saves.awaitSaved(player, function(saved)
				return next(saved.pendingTrades or {}) ~= nil
			end, 10)
		end
	end,
	maxValueRatio = Rules.TRADE.maxValueRatio,
})
local asked: { [Player]: Player } = {}
local tradeOf: { [Player]: any } = {}
local tradeSync = Instance.new("RemoteEvent")
tradeSync.Name = "TradeSync"
tradeSync.Parent = remotes
local function syncTrade(trade: any, open: boolean)
	for index, player in trade.players do
		local other = trade.players[3 - index]
		tradeOf[player] = if open then trade else nil
		local view = open and Rules.tradeView(Config, trade, player, other, saves.get(other))
		tradeSync:FireClient(player, view or nil)
		local data = saves.get(player)
		if data then
			inventorySync:FireClient(player, data.inventory)
		end
	end
end

remote("TradeAsk", { "integer(1,9007199254740992)" }, function(player, _, userId)
	local other = Players:GetPlayerByUserId(userId)
	local trade = other
		and saves.get(other)
		and Rules.canTrade(eggIsPaid, tradingAllowed, player, other)
		and Trades.ask(asked, player, other)
		and trades.open(player, other)
	if trade then
		syncTrade(trade, true)
	end
end)
remote(
	"TradeOffer",
	{ Validate.list(Validate.string(16), Rules.TRADE.size) },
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
		local both = trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]]
		syncTrade(trade, not both)
	end
end)
remote("TradeCancel", {}, function(player)
	local trade = tradeOf[player]
	if trade then
		trades.close(trade)
		syncTrade(trade, false)
	end
end)

-- The world from the spec: its art-first map (#755) when it names one that loads with every
-- marker, else the primitive build (#723): spawn plaza, one gated area per zone climbing upward.
-- Every engine type World uses through `rbx` (RobloxCompile.spec checks the list matches).
local rbx = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
	Vector2 = Vector2,
	NumberRange = NumberRange,
	NumberSequence = NumberSequence,
	ColorSequence = ColorSequence, -- the critters' Beam strings (12-27)
	UDim = UDim,
	Font = Font,
}
rbx.UDim2, rbx.Enum = UDim2, Enum
local artDeps = {
	load = function(assetId) -- InsertService inline: init sits at Luau's 200 local registers
		return game:GetService("InsertService"):LoadAsset(assetId)
	end,
	parent = workspace,
	new = Instance.new,
	warn = warn,
}
-- A game's egg models (games/<slug>/assets/EggMeshes/<EggName>) stand at each hatch
-- station when one matches the egg's name with spaces stripped; else the ball (#888).
local eggStore = game:GetService("ReplicatedStorage"):FindFirstChild("EggMeshes")
local world = World.build(Config, Rules, MapKit, rbx, workspace, function(name, at, root, into)
	local source = World.eggModel(eggStore, name)
	return source and ArtWorld.place(source:Clone(), name, 5, at, root, into, artDeps)
end)
afkPad = world.afk
-- Beside a hand-built map the side-game area moves to spec world.arcade; the zone gates go,
-- since the map's own islands are the zones (Go lands there).
local arcade = World.shift(Config, rbx)
local spec: any = Config -- world is optional, so the sample game's Config type lacks it
local hasArcade = spec.world ~= nil and spec.world.arcade ~= nil
if hasArcade then
	world.root:PivotTo(arcade * world.root:GetPivot())
	for _, area in world.root.Zones:GetChildren() do
		local gate = area:FindFirstChild("Gate")
		if gate then
			gate:Destroy()
		end
	end
end
local markers = ArtWorld.start(Config, artDeps, Players, task.spawn, function()
	return Markers.anchors(World.anchors(Config, world))
end)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)
-- The next-buy teaser island floats above spawn (#888, first 60 seconds).
World.nextIsland(Config, MapKit, rbx, world.root)
-- Sky depth (#1168): far floating islands and drifting clouds round a hand-built map.
for _, map in workspace:GetChildren() do
	if map ~= world.root and map:IsA("Model") and map:FindFirstChild("Zones") then
		require(script.SkyDepth).dress(map, rbx, MapKit, spec.slug or "simulator", workspace)
	end
end
-- The fuse machine and enchant altar props carry the prompts the client panels open on.
World.machines(Config, rbx, world.root, Rules.MACHINE_TEXT)
-- "Go AFK" (#972): when the spec names the island place, the cloud's pad offers the hop.
-- publish.afkPlaceId is optional, so read it untyped (the CI sample Config lacks it).
local afkPlaceId = Config.publish and (Config.publish :: any).afkPlaceId
if afkPlaceId and world.afk then
	require(script.GoAfk).offer({
		rbx = rbx,
		teleport = teleport,
	}, world.afk, afkPlaceId, Rules.AFK.name, Rules.AFK_TEXT.go)
end
local artPets = ArtWorld.pets(Config, artDeps, 2, task.spawn) -- pet models, 2 studs like the balls
-- A game's own pet models (games/<slug>/assets/PetMeshes/<petId>) come first, at 3 studs:
-- detailed generated critters read better a little bigger than the 2-stud balls.
local petStore = game:GetService("ReplicatedStorage"):FindFirstChild("PetMeshes")
local petModels = {
	make = function(id: string, at: any, root: any, into: any): any?
		local source = petStore and petStore:FindFirstChild(id)
		if not source then
			return artPets.make(id, at, root, into)
		end
		return ArtWorld.place(source:Clone(), id, 3, at, root, into, artDeps)
	end,
}
local function showPets(player: Player, data: any)
	if player.Character then -- equipped pets fly beside their owner
		local equipped, levels =
			inventory:equipped(data), World.levels(data.inventory, inventory.collection.byId)
		local pets = World.pets(Config, MapKit, rbx, player.Character, equipped, petModels, levels)
		if pets then
			World.own(pets, player)
		end
	end
end

-- The tour's Skip chip (#1213): ends the flow for good; it changes no reward.
remote("SkipTour", {}, function(player)
	onboarding.skip(player)
	onboarding.publish(player)
end)

remote("Equip", { "string(0,16)", "boolean" }, function(player, data, uid, equipped)
	if not trades.escrowed(player, uid) then -- an offered pet stays as offered
		inventory:setEquipped(data, uid, equipped)
		if equipped and #inventory:equipped(data) > 0 then
			onboarding.did(player, "Equip")
		end
	end
	showPets(player, data)
	inventorySync:FireClient(player, data.inventory)
end)
-- Inventory tools (#1209, server/CritterTools): Equip Best, lock, multi-select release.
require(script.CritterTools).mount({
	config = Config,
	shelf = require(ReplicatedStorage.Simulator.CritterShelf),
	remote = remote,
	inventory = inventory,
	held = function(player, uid)
		return trades.escrowed(player, uid)
	end,
	petOf = Rules.pet,
	sync = function(player, data)
		showPets(player, data)
		inventorySync:FireClient(player, data.inventory)
	end,
	analytics = analytics,
})

local zoneIds = {}
for _, zone in Config.zones do
	table.insert(zoneIds, zone.id)
end
-- The endless sky (#1756): generated zones past the spec (shared/ZoneGen) build lazily near the
-- farthest zone anyone owns (server/ZoneWorld); zone remotes take their ids up to ZoneGen.MAX.
skyZones = require(script.ZoneWorld).start(Config, rbx, MapKit, workspace)
skyZones.gen = require(ReplicatedStorage.Simulator.ZoneGen)
function skyZones.arg(value: any): boolean
	return type(value) == "string" and #value <= 16 and skyZones.gen.number(Config, value) ~= nil
end

remote("UnlockZone", { skyZones.arg }, function(player, data, zoneId)
	if Rules.unlockZone(Config, economy, player, data, zoneId) then
		skyZones.ensure(Rules.farthest(Config, data))
		questProgress(player, data, "unlockZone", 1)
		local first = Tour.firstZone(Config)
		if first and zoneId == first.id then -- the zone the tour names, not any paid zone
			onboarding.did(player, "Zone")
		end
	end
end)

-- Fuse machine (#888): `count` same-critter uids fuse into a form and pay Shards.
-- Rules check, the server moves the save; the panel animates off FuseSync.
-- `fuse` is optional in the spec, so read it untyped (the CI sample Config lacks it).
local fuseSpec = (Config :: any).fuse
if fuseSpec then
	local fuseSync = Instance.new("RemoteEvent")
	fuseSync.Name, fuseSync.Parent = "FuseSync", remotes
	local uids = table.create(fuseSpec.count, "string(0,16)")
	remote("FuseCritter", uids, function(player, data, ...)
		local ok, form = Rules.fuseCritter(
			Config,
			economy,
			inventory,
			player,
			data,
			{ ... },
			function()
				return rng:NextNumber()
			end,
			function(uid)
				return trades.escrowed(player, uid) -- an offered pet can't be consumed
			end
		)
		if ok then
			inventorySync:FireClient(player, data.inventory)
			fuseSync:FireClient(player, { form = form, shards = fuseSpec.shards or 0 })
		end
	end)
end

-- Enchant altar (#888): one enchant per critter, charged in the fuse's Shards.
local enchantSpec = (Config :: any).enchant
if enchantSpec then
	local enchantSync = Instance.new("RemoteEvent")
	enchantSync.Name, enchantSync.Parent = "EnchantSync", remotes
	local enchantIds = {}
	for _, enchant in enchantSpec.enchants do
		table.insert(enchantIds, enchant.id)
	end
	remote(
		"EnchantCritter",
		{ "string(0,16)", `enum({table.concat(enchantIds, "|")})` },
		function(player, data, uid, enchantId)
			if
				Rules.enchantCritter(Config, economy, player, data, uid, enchantId, function(u)
					return trades.escrowed(player, u) -- an offered pet can't be stamped
				end)
			then
				inventorySync:FireClient(player, data.inventory)
				enchantSync:FireClient(player, { enchant = enchantId })
			end
		end
	)
end

-- A hand-built map in Workspace (games/<slug>/map/*.rbxm) tags its own Spawn and ZoneSpawn
-- parts (`zone` attribute): Go lands on its islands, not the primitive pads, and players
-- spawn on its hub, so the template's plaza spawn steps aside.
local CollectionService = game:GetService("CollectionService")
local function mapped(tag: string, zone: number?): BasePart?
	for _, item in CollectionService:GetTagged(tag) do
		if
			item:IsA("BasePart")
			and item:IsDescendantOf(workspace)
			and not item:IsDescendantOf(world.root)
			and (zone == nil or item:GetAttribute("zone") == zone)
		then
			return item
		end
	end
	return nil
end
-- Sky bands (#1142): a hand-built map's landing per zone, for the client's zone cards
-- (SkyBands.pads reads these; its islands spread far apart, so height alone can't tell them).
for n = 1, #Config.zones do
	local pad = if n == 1 then mapped("Spawn") else mapped("ZoneSpawn", n)
	if pad then
		workspace:SetAttribute(`SkyPad{n}`, pad.Position)
	end
end
-- Beside the hub's HatchStation: the Heroic egg's fallback spot and the Sky Lift's pad (#981).
local function besideHatch(): CFrame?
	local own = mapped("HatchStation")
	local hub = if own then own.CFrame else markers() and markers().cframe("HatchStation")
	return hub and hub * CFrame.new(12, 0, 0)
end
-- The Sky Lift (#981): while the fortress is up, its pad carries players onto the deck.
if spec.event then
	require(script.SkyLift).run(rbx, besideHatch)
end
-- Heroic Critter Egg (#981): sold only while the event runs, for earned event currency.
if spec.event and EventEgg.spec(spec) then
	local critterEgg = CritterEgg.new(Config, Rules, EventEgg, {
		economy = economy,
		inventory = inventory,
		on = function()
			return (Rules.event(Config, os.time(), game.PlaceId))
		end,
		random = function()
			return rng:NextNumber()
		end,
		held = function(player, uid)
			return trades.escrowed(player, uid)
		end,
		hatched = function(player, data, id)
			require(script.RarePulls).announce({
				remote = rewardToast,
				rarities = Config.collection.rarities,
				analytics = analytics,
			}, player, Rules.hatchToast(Config, player.DisplayName, id))
			questProgress(player, data, "hatch", 1)
		end,
		sync = function(player, data)
			inventorySync:FireClient(player, data.inventory)
		end,
		-- Static Pack sells the event currency for Robux, so the egg is a paid random item.
		restricted = function(player)
			return Rules.isPaid(Config, Config.event.currency) and policy.restricted(player)
		end,
	})
	remote("HatchEventEgg", { "boolean" }, critterEgg.hatch)
	critterEgg.run(Players, saves.get, besideHatch)
end
local plazaSpawn = world.root.Plaza:FindFirstChild("Spawn")
if mapped("Spawn") and plazaSpawn then
	plazaSpawn.Enabled = false
end
-- Spawn perks (#888): the 2x Breeze orb and the 2x Luck potion stand at the live spawn pad.
-- A map may tag many Spawn pads (Kite Rush's hub has 16): the perks stand at their centre,
-- facing like the first. On a map they join the pad's island model, so the Patchwork Sky's
-- tilt (which moves every part of an island and restores it) carries them along.
local spawnPad: any = mapped("Spawn") or plazaSpawn
local spawnAt: CFrame? = spawnPad and spawnPad.CFrame
if mapped("Spawn") then
	local sum, count = Vector3.zero, 0
	for _, item in CollectionService:GetTagged("Spawn") do
		if
			item:IsA("BasePart")
			and item:IsDescendantOf(workspace)
			and not item:IsDescendantOf(world.root)
		then
			sum, count = sum + item.Position, count + 1
		end
	end
	spawnAt = spawnPad.CFrame.Rotation + sum / count
end
local spawnHome: any = if mapped("Spawn") and spawnPad.Parent:IsA("Model")
	then spawnPad.Parent
	else world.root
if Rules.spawnPerks(Config) and spawnAt then
	local perks = SpawnPerks.build(Config, Rules, rbx, spawnHome, spawnAt)
	SpawnPerks.wire(Config, Rules, perks, {
		rbx = rbx,
		data = saves.get,
		economy = economy,
		player = function(hit)
			return hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		end,
		now = os.time,
		taken = function(player) -- the HUD sees the new cooldown and price at once
			local data = saves.get(player)
			player:SetAttribute("SpawnOrb", Rules.orbLeft(Config, data, os.time()))
			player:SetAttribute("PotionPrice", Rules.potionPrice(Config, data))
		end,
	})
end
-- A bridge from the arcade plaza to the map's hub: head for the hub's spawns and stop at the
-- first walkable ground the map has under that line (level with the plaza, not a lower rim),
-- so it meets the hub whatever the map's shape.
local bridgeFoot: CFrame? = nil -- the bridge's plaza end, facing the hub (the Sand-Portal's spot)
if hasArcade and mapped("Spawn") then
	local sum, count = Vector3.zero, 0
	for _, item in CollectionService:GetTagged("Spawn") do
		if item:IsA("BasePart") and not item:IsDescendantOf(world.root) then
			sum, count = sum + item.Position, count + 1
		end
	end
	local plaza = world.root.Plaza.Floor
	local from = plaza.Position + Vector3.new(0, plaza.Size.Y / 2, 0)
	local toward = Vector3.new(sum.X / count - from.X, 0, sum.Z / count - from.Z).Unit
	local look = RaycastParams.new()
	look.FilterType, look.FilterDescendantsInstances =
		Enum.RaycastFilterType.Exclude, { world.root }
	for step = World.PLAZA / 2, 800, 4 do
		local hit = workspace:Raycast(
			from + toward * step + Vector3.new(0, 60, 0),
			Vector3.new(0, -120, 0),
			look
		)
		if hit and hit.Position.Y > from.Y - 3 then
			local start, finish = from + toward * (World.PLAZA / 2 - 2), from + toward * (step + 6)
			bridgeFoot = CFrame.lookAt(start, start + toward)
			local bridge = Instance.new("Part")
			bridge.Name, bridge.Anchored, bridge.Material =
				"ArcadeBridge", true, Enum.Material.WoodPlanks
			bridge.Size = Vector3.new(12, 1, (finish - start).Magnitude)
			bridge.CFrame = CFrame.lookAt((start + finish) / 2, finish) * CFrame.new(0, -0.5, 0)
			bridge.Color = Color3.fromRGB(196, 150, 96)
			bridge.Parent = world.root
			-- (#974) rope rails and wooden posts along both edges, like the map's walkways.
			local right, len = bridge.CFrame.RightVector, bridge.Size.Z
			for side = -1, 1, 2 do
				local rail = Instance.new("Part")
				rail.Name, rail.Anchored = "RopeRail", true
				rail.Size = Vector3.new(0.35, 0.35, len)
				rail.CFrame = bridge.CFrame * CFrame.new(side * 5.4, 3.6, 0)
				rail.Color, rail.Material = Color3.fromRGB(180, 150, 110), Enum.Material.Fabric
				rail.Parent = world.root
			end
			for d = 4, len - 2, 12 do
				for side = -1, 1, 2 do
					local post = Instance.new("Part")
					post.Name, post.Anchored, post.Material = "RailPost", true, Enum.Material.Wood
					post.Size = Vector3.new(0.8, 4, 0.8)
					post.CFrame =
						CFrame.new(start + toward * d + right * (side * 5.4) + Vector3.new(0, 2, 0))
					post.Color = Color3.fromRGB(122, 84, 50)
					post.Parent = world.root
				end
			end
			break
		end
	end
end

-- The Swirling Sand-Portal (#1017): beside the bridge foot while the dune event runs; it hops to
-- the event place once publish.eventPlaceIds.dune is set (read untyped: the CI stub lacks it).
local duneView = Rules.eventView(Config, "dune")
local portalFloor = hasArcade and world.root.Plaza.Floor
if duneView and portalFloor then
	local SandPortal = require(script.SandPortal)
	-- On the plaza beside the bridge's foot, facing the hub. The floor disc stands on its side,
	-- so its thickness is Size.X and its walkable top is Size.X / 2 above its centre.
	local heading = if bridgeFoot then bridgeFoot.LookVector else -Vector3.zAxis
	local spot = SandPortal.spot(portalFloor.Position, heading, World.PLAZA / 2)
	local top = portalFloor.Position.Y + portalFloor.Size.X / 2
	local ground = Vector3.new(spot.X, top, spot.Z)
	local portalAt = CFrame.lookAt(ground, ground + Vector3.new(heading.X, 0, heading.Z))
	local portal = SandPortal.start({
		rbx = rbx,
		on = function()
			return (Rules.event(duneView, os.time(), game.PlaceId))
		end,
		placeId = Rules.eventPlaceId(Config :: any, "dune"),
		teleport = teleport,
		playerOf = function(hit)
			return hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		end,
	}, portalAt, world.root, Rules.DUNE_TEXT, os.clock)
	task.spawn(function()
		while true do
			task.wait(5)
			portal.refresh()
		end
	end)
end

-- Island dressing (#1168): a hand-built map's islands get layered cliffs and waterfalls, inside
-- each island's model so the Patchwork Sky below tilts them with it; then the zone gates.
for _, map in workspace:GetChildren() do
	if map ~= world.root and map:IsA("Model") and map:FindFirstChild("Zones") then
		local plaza = if hasArcade then { { x = arcade.X, z = arcade.Z } } else nil
		require(script.IslandDress).dress(map.Zones, rbx, MapKit, spec.slug or "simulator", plaza)
		require(script.GateWorld).start(map, Config, rbx, plaza) -- the hub's zone gates (#1193)
	end
end

-- Patchwork Sky (#981): while the event is on, the map's islands tilt and get stitched.
if spec.event then
	-- The keep's build lands it in the workspace as the event starts: everyone here sees it
	-- descend (#1216). A server that boots mid-event has no one to show it to yet.
	CollectionService:GetInstanceAddedSignal("SovereignFortress"):Connect(function(keep)
		cinema.play(Players:GetPlayers(), "keep", keep:GetPivot().Position)
	end)
	local floor = hasArcade and world.root.Plaza.Floor
	local at = floor and floor.Position + Vector3.yAxis
	Patchwork.start(Config, Rules, rbx, world.root, at, function(player, kind)
		local data = saves.get(player)
		if data then
			questProgress(player, data, kind, 1)
		end
	end)
end

local function enterZone(player: Player, data: any, zoneId: string): boolean
	local index = table.find(zoneIds, zoneId)
	local own = index and (if index == 1 then mapped("Spawn") else mapped("ZoneSpawn", index))
	local character = player.Character
	local landing = if own then own.CFrame else ArtWorld.landing(markers(), Config.zones, zoneId)
	local far = Rules.isUnlocked(Config, data, zoneId) and skyZones.landing(zoneId)
	if far then -- a generated island (#1756): stream it in before the character arrives
		landing = far
		pcall(player.RequestStreamAroundAsync, player, far.Position, 10)
	end
	if Rules.isUnlocked(Config, data, zoneId) and character and landing then
		zoneOf[player] = zoneId
		player:SetAttribute("Zone", zoneId) -- the zone map's "you are here" marker (#1181)
		character:PivotTo(landing + Vector3.new(0, 5, 0))
		return true
	end
	return false
end
-- Camera cutscenes (#1215): played once per save; their islands sit where enterZone lands.
require(script.Cutscenes).start({
	ids = require(ReplicatedStorage.Simulator.CutscenePath).ids(Config),
	zones = Config.zones,
	remote = remote,
	analytics = analytics,
	at = function(index: number): CFrame?
		local own = if index == 1 then mapped("Spawn") else mapped("ZoneSpawn", index)
		return if own then own.CFrame else ArtWorld.landing(markers(), Config.zones, zoneIds[index])
	end,
	-- the zone model's bounding box (#1569): a cutscene's parked eyes frame it from
	-- outside, never from inside. Server-side because the client can't box an Atomic
	-- model it has not streamed yet.
	box = function(index: number): { centre: Vector3, size: Vector3, top: number }?
		for _, map in workspace:GetChildren() do
			local zones = map:IsA("Model") and map ~= world.root and map:FindFirstChild("Zones")
			if zones then
				for _, model in zones:GetChildren() do
					if tonumber((model.Name:match("^(%d+)_"))) == index and model:IsA("Model") then
						local cf, size = model:GetBoundingBox()
						return {
							centre = cf.Position,
							size = size,
							top = cf.Position.Y + size.Y / 2,
						}
					end
				end
			end
		end
		return nil
	end,
	world = workspace,
	spawn = task.spawn,
	wait = task.wait,
})
remote("EnterZone", { skyZones.arg }, function(player, data, zoneId)
	enterZone(player, data, zoneId)
end)
-- The Journey zone map (#1181): opening it and flying from it are funnel steps. A fly is only
-- an intent; enterZone checks the zone is unlocked, as for EnterZone.
remote("MapOpen", {}, function(player)
	analytics.custom(player, "ZoneMapOpened", 1)
end)
-- The hub's zone gates (#1193): a gate's prompt or veil is a funnel step only; the UnlockZone
-- and EnterZone it fires beside this check the save.
remote(
	"GateUsed",
	{ "enum(unlock|travel)", skyZones.arg },
	function(player, _, how, zoneId) -- a generated island's gate too (#1756)
		local index = skyZones.gen.number(Config, zoneId)
		if how == "unlock" then
			analytics.custom(player, "ZoneGateUnlock", index)
		else
			analytics.custom(player, "ZoneGateTravel", index)
		end
	end
)
-- The friends chip's invite (#1212): opening the Roblox prompt and sending from it are funnel
-- steps only; the server pays invites from join data (Invites), never from this.
remote("InvitePrompt", { "enum(open|sent)" }, function(player, _, step)
	if step == "sent" then
		analytics.custom(player, "InviteSent", 1)
	else
		analytics.custom(player, "InvitePrompted", 1)
	end
end)
remote("MapFly", { skyZones.arg }, function(player, data, zoneId)
	if enterZone(player, data, zoneId) then
		analytics.custom(player, "ZoneMapFlew", skyZones.gen.number(Config, zoneId) :: number)
	end
end)
-- Zone Warp pass: the Warp list's intent; enterZone checks the zone is unlocked.
remote("Warp", { skyZones.arg }, function(player, data, zoneId)
	if perkOf(player, "warp") > 0 then
		enterZone(player, data, zoneId)
	end
end)

-- Stall nudge (#1756): the 7-day economy sim shows a player who never hatches can't climb the
-- curve past the early gates, so a player parked at a locked zone gate for HatchNudge.STALL
-- seconds without ever hatching gets one toast naming the nearest egg — the game teaches the
-- loop instead of easing it. The save's data.hatchNudge flag keeps the nudge once-ever.
task.spawn(function()
	local ZoneGateRules = require(ReplicatedStorage.Simulator.ZoneGates)
	local HatchNudge = require(ReplicatedStorage.Simulator.HatchNudge)
	local sold = {}
	for _, egg in Rules.eggs(Config) do
		sold[egg.id] = egg
	end
	local firstEgg = sold[Config.zones[1].id]
	local stands: { HatchNudge.Egg }? = nil -- gathered once; nothing moves the world's eggs
	local function eggStands(): { HatchNudge.Egg }
		if stands then
			return stands
		end
		local list: { HatchNudge.Egg } = {}
		for _, item in CollectionService:GetTagged("HatchStation") do
			-- a hand-built map's own stands; the template plaza's pedestal is below
			if
				item:IsA("BasePart")
				and item:IsDescendantOf(workspace)
				and not item:IsDescendantOf(world.root)
			then
				local at = item.Position
				table.insert(list, { id = firstEgg.id, name = firstEgg.name, x = at.X, z = at.Z })
			end
		end
		for _, d in world.root:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "EggPedestal" then
				local zone = d.Parent and d.Parent:GetAttribute("Zone") or Config.zones[1].id
				local egg = sold[zone] or firstEgg
				local at = d.Position
				table.insert(list, { id = egg.id, name = egg.name, x = at.X, z = at.Z })
			end
		end
		stands = list
		return list
	end
	local stall: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		stall[player] = nil
	end)
	while true do
		task.wait(1)
		local gates = {}
		for _, gate in CollectionService:GetTagged(ZoneGateRules.TAG) do
			local zone = gate:GetAttribute("Zone")
			local step = if gate:IsA("Model") then gate.PrimaryPart else nil
			if type(zone) == "string" and step then
				local at = step.Position
				table.insert(gates, { zone = zone, x = at.X, z = at.Z })
			end
		end
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if data and root then
				local at = (root :: BasePart).Position
				local near = HatchNudge.stalledAt(gates, { x = at.X, z = at.Z }, function(zoneId)
					return not Rules.isUnlocked(Config, data, zoneId)
				end)
				stall[player] = if near then (stall[player] or 0) + 1 else 0
				if
					HatchNudge.shouldNudge(
						stall[player] or 0,
						HatchNudge.hatched(data),
						data.hatchNudge
					)
				then
					data.hatchNudge = true
					local egg = HatchNudge.nearestEgg(eggStands(), { x = at.X, z = at.Z })
						or firstEgg
					hooks:FireClient(
						player,
						"nudge",
						HatchNudge.SHOW,
						HatchNudge.hint(egg, Config.train.currency)
					)
				end
			end
		end
	end
end)

-- A player's character root and one Train at their current gain, for Sky Rings and tangle duels.
local dive: any -- built before the tutorial runner and hub; wired once they exist
local function rootAt(player: Player): { x: number, y: number, z: number }?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local at = root and (root :: BasePart).Position
	return at and { x = at.X, y = at.Y, z = at.Z }
end
local function trainNow(player: Player): number
	local data = saves.get(player)
	return if data then gainOf(player, data) else 0
end

-- Sky Rings (#852 lane D, spec rings): a ring trail opens above the train pad on the shared
-- clock. The seed and anchor are published so clients draw the same rings; a pass is judged here.
local rings: any = nil
if Config.rings then
	local seed = Random.new():NextInteger(1, 1000000)
	workspace:SetAttribute("RingSeed", seed)
	local function anchor(): any
		local pad = markers() and markers().cframe("TrainPad")
		return pad and { x = pad.Position.X, y = pad.Position.Y, z = pad.Position.Z }
	end
	rings = Rings.new(Config.rings, seed, SkyRings, {
		anchor = anchor,
		at = rootAt,
		gain = trainNow,
		pay = function(player, breeze, rare)
			local data = saves.get(player)
			if not data then
				return {}
			end
			local amount = breeze * (perksOfData(data).goldenBreeze and 2 or 1) -- #976 Golden Breeze
			economy:apply(player, data, {
				currency = Config.train.currency,
				amount = amount,
				reason = "Gameplay",
			})
			local rewards = { { currency = Config.train.currency, amount = amount } }
			local zone = zoneOf[player] or Config.zones[1].id
			local critter = rare and SkyRings.critter(Config, zone, math.random())
			if critter and inventory:add(data, critter) then -- add returns nil when inventory is full
				table.insert(rewards, { item = Rules.petName(Config, critter) })
				inventorySync:FireClient(player, data.inventory)
			end
			dropPart(player, data) -- a finished run may drop a Workshop part too
			return rewards
		end,
		roll = math.random,
	})
	remote("PassRing", { `integer(1,{Config.rings.count})` }, function(player, _data, i)
		rings.pass(player, workspace:GetServerTimeNow(), i)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			rings.tick(workspace:GetServerTimeNow())
			local at = anchor()
			workspace:SetAttribute("RingAnchor", at and Vector3.new(at.x, at.y, at.z))
		end
	end)
end

-- Tangle duels (#852 lane G, spec tangle): players whose kites fly close tangle into a short
-- timing game; TangleSync tells both clients when it starts and who won, judged here.
local _minigameHub, tangleApi -- wire later; the closures below read them (tutorials: above)
if Config.tangle then
	local tangleSync = Instance.new("RemoteEvent")
	tangleSync.Name, tangleSync.Parent = "TangleSync", remotes
	local tangle = Tangle.new(Config.tangle, TangleDuel, {
		players = function()
			return Players:GetPlayers()
		end,
		at = rootAt,
		gain = trainNow,
		pay = function(player, breeze)
			local data = saves.get(player)
			if data then
				economy:apply(
					player,
					data,
					{ currency = Config.train.currency, amount = breeze, reason = "Gameplay" }
				)
			end
		end,
		publish = function(player, state)
			tangleSync:FireClient(player, state)
		end,
		enter = function(player)
			return tutorials.active(player, "tangle") or tutorials.enter(player, "tangle")
		end,
		advance = function(player, event)
			return tutorials.advance(player, "tangle", event)
		end,
		hub = function()
			return _minigameHub
		end,
	})
	tangleApi = tangle
	remote("TangleTap", {}, function(player)
		tangle.tap(player, workspace:GetServerTimeNow())
	end)
	Players.PlayerRemoving:Connect(tangle.leave)
	task.spawn(function()
		while true do
			task.wait(1)
			tangle.tick(workspace:GetServerTimeNow())
		end
	end)
end

-- Kite skydiving (#1167, spec dive): a prompt on the `from` island's ZoneSpawn drops the player
-- over the hub's target pad, and KiteDive judges the fall from the server's own samples: rings,
-- the flare's height and the landing. DiveSync tells the diver what the server saw (start, ring,
-- flare, end, wait) and everyone the best-dive board. The client sends only the DiveFlare intent.
if (Config :: any).dive then
	local diveSpec = (Config :: any).dive
	local DiveScore = require(ReplicatedStorage.Simulator.DiveScore)
	local diveSync = Instance.new("RemoteEvent")
	diveSync.Name, diveSync.Parent = "DiveSync", remotes
	local pads: { [string]: Vector3 }, jumps = {}, {} -- the target pad; the sites' jump pads
	local function point(name: string): any
		local at = pads[name]
		return at and { x = at.X, y = at.Y, z = at.Z }
	end
	dive = require(script.KiteDive).new(
		diveSpec,
		require(ReplicatedStorage.Simulator.Skydive),
		DiveScore,
		{
			jumps = function()
				return jumps
			end,
			land = function()
				return point("land")
			end,
			at = rootAt,
			place = function(player, drop, land)
				local character, at = player.Character, Vector3.new(drop.x, drop.y, drop.z)
				if character then
					character:PivotTo(CFrame.lookAt(at, Vector3.new(land.x, drop.y, land.z)))
				end
			end,
			now = function()
				return workspace:GetServerTimeNow()
			end,
			seed = function()
				return Random.new():NextInteger(1, 1000000)
			end,
			gain = trainNow,
			pay = function(player, breeze)
				local data = saves.get(player)
				if data then
					local paid =
						{ currency = Config.train.currency, amount = breeze, reason = "Gameplay" }
					economy:apply(player, data, paid)
				end
			end,
			name = function(player)
				return player.DisplayName
			end,
			send = function(player, kind, payload)
				diveSync:FireClient(player, kind, payload)
			end,
			broadcast = function(kind, payload)
				diveSync:FireAllClients(kind, payload)
			end,
			-- the plaza HUD hides while a dive is live
			session = require(ReplicatedStorage.Simulator.MinigameSession),
			atlas = function(player) -- a Sky Atlas dive (#1756 E3): its drop and the goal check
				return _minigameHub.params(player, "dive")
			end,
			report = function(player, run)
				_minigameHub.report(player, "dive", run)
			end,
		}
	)
	-- The two pads, once the map's markers are up: glowing discs that never collide. A hand-built
	-- map's own markers come first, as enterZone lands players on them.
	local function marker(tag: string, zone: number?): Vector3?
		local own = mapped(tag, zone)
		local cf = if own then own.CFrame else markers() and markers().cframe(tag, zone)
		return cf and cf.Position
	end
	task.spawn(function()
		local index = table.find(zoneIds, diveSpec.from)
		while not (marker("ZoneSpawn", index) and marker("Spawn")) do
			task.wait(1)
		end
		local land = if diveSpec.land
			then Vector3.new(diveSpec.land.x, diveSpec.land.y, diveSpec.land.z)
			else (marker("Spawn") :: Vector3) + Vector3.new(0, 0, 30) -- beside spawn
		pads.land = land
		local theme = (Config :: any).theme or { primary = "#4dabf7", accent = "#ffd43b" }
		local function disc(name: string, at: Vector3, hex: string): BasePart
			local part = Instance.new("Part")
			part.Name, part.Shape, part.Anchored = name, Enum.PartType.Cylinder, true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Material, part.Color, part.Transparency =
				Enum.Material.Neon, Color3.fromHex(hex), 0.4
			part.Size = Vector3.new(0.4, diveSpec.pad * 2, diveSpec.pad * 2)
			part.CFrame = CFrame.new(at + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			part.Parent = workspace
			return part
		end
		disc("DiveTargetPad", land, theme.primary)
		-- A jump pad per drop site (#1756): the islands after the hub, each higher further out;
		-- `from`'s pad keeps the tutorial's DiveJumpPad name, the rest are DiveJumpPad<n>.
		local sites = require(ReplicatedStorage.Simulator.DiveCourse).sites(
			{ table.unpack(zoneIds, 2) },
			diveSpec.height
		)
		for i, site in sites do
			local at = marker("ZoneSpawn", table.find(zoneIds, site.zone))
			if at then
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText, prompt.ObjectText = DiveScore.TEXT.prompt, diveSpec.name
				prompt.MaxActivationDistance, prompt.RequiresLineOfSight = diveSpec.pad, false
				local name = if site.zone == diveSpec.from then "DiveJumpPad" else `DiveJumpPad{i}`
				prompt.Parent = disc(name, at, theme.accent)
				prompt.Triggered:Connect(function(player)
					dive.start(player)
				end)
				table.insert(jumps, { x = at.X, y = at.Y, z = at.Z, height = site.height })
			end
		end
	end)
	remote("DiveFlare", {}, function(player)
		dive.flare(player)
	end)
	game:GetService("RunService").Heartbeat:Connect(dive.step)
	Players.PlayerAdded:Connect(function(player)
		diveSync:FireClient(player, "board", dive.board())
	end)
	Players.PlayerRemoving:Connect(dive.leave)
end

-- Storm Piñata (#888): the whole server clicks one cloud each window; on burst it rains
-- Breeze orbs that touch-pay through gainOf, so every multiplier stacks. The client shows
-- the countdown itself from the shared clock; PinataSync pushes hits and the burst.
if Rules.minigames(Config).pinata then
	local pinataSync = Instance.new("RemoteEvent")
	pinataSync.Name, pinataSync.Parent = "PinataSync", remotes
	local cloud = World.pinata(Config, MapKit, rbx, world.root)
	cloud:PivotTo(arcade * cloud:GetPivot())
	local pinata = Pinata.new(Config, Rules, {
		players = function()
			return Players:GetPlayers()
		end,
		publish = function(player, state)
			pinataSync:FireClient(player, state)
		end,
		-- the model's countdown/VFX lane reads these like HurricaneAt (#888)
		clock = function(opensAt, endsAt)
			workspace:SetAttribute("PinataAt", opensAt)
			workspace:SetAttribute("PinataEndsAt", endsAt)
		end,
		-- the plaza HUD hides for the round's hitters
		session = require(ReplicatedStorage.Simulator.MinigameSession),
		-- The burst's card (#1756 bug 5): a hitter's own clicks are the score.
		record = function(player, score)
			local data = saves.get(player)
			return data
				and require(ReplicatedStorage.Simulator.MinigameStats).record(data, {
					id = "pinata",
					score = score,
					outcome = "win",
					spec = { stars = { 10, 30, 60 } },
				}, os.time())
		end,
		send = function(player, result)
			result.go = "pinata"; -- the card's Again travels to the cloud (GoMinigame)
			(remotes:FindFirstChild("MinigameResult") :: RemoteEvent):FireClient(player, result)
		end,
		burst = function(orbs)
			for _, orb in World.orbs(Config, MapKit, rbx, cloud, orbs, os.time()) do
				orb.Touched:Connect(function(hit)
					local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
					local data = player and saves.get(player)
					if data and orb.Parent then
						orb:Destroy()
						local gain = gainOf(player, data)
							* Rules.pinataOrb(Config)
							* (perksOfData(data).goldenBreeze and 2 or 1) -- #976 Golden Breeze
						economy:apply(
							player,
							data,
							{ currency = Config.train.currency, amount = gain, reason = "Gameplay" }
						)
						rush.earned(player, gain, os.time())
						questProgress(player, data, "earn", gain)
					end
				end)
			end
		end,
	})
	remote("PinataClick", {}, function(player, data)
		local hit, burst = pinata.click(player, os.time())
		if hit then
			payStatic(player, data, "pinataHit", 1)
		end
		for _, hitter in if burst then pinata.hitters() else {} do
			local saved = saves.get(hitter)
			if saved then
				payStatic(hitter, saved, "pinataBreak", 1)
			end
		end
	end)
	task.spawn(function()
		while true do
			pinata.tick(os.time())
			task.wait(1)
		end
	end)
end

-- Tutorials (#1611): a first entry into any minigame is its guided run (shared/Tutorials).
tutorials = (function()
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = "TutorialSync", remotes
	return require(ReplicatedStorage.Simulator.Tutorials).new({
		save = saves.get,
		push = function(player, payload)
			event:FireClient(player, payload)
		end,
		tutor = function(player, data, id, kind, index) -- the tutorial funnel (#1756)
			require(script.Funnel).tutor(analytics, player, data, id, kind, index)
		end,
	})
end)()
Players.PlayerRemoving:Connect(tutorials.leave)

-- MinigameHub (#1756 C5): every minigame's session, result card and weekly board. Games take
-- the hub in their deps; the result card's Again / Leave come back on MinigameIntent.
_minigameHub = (function() -- the game lanes (D6, R8, V2, G2, T2) take it in their deps
	local syncEvent, resultEvent = Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
	syncEvent.Name, syncEvent.Parent = "MinigameSync", remotes
	resultEvent.Name, resultEvent.Parent = "MinigameResult", remotes
	local weekly: { [string]: any } = {}
	local hub = require(script.MinigameHub).new({
		session = require(ReplicatedStorage.Simulator.MinigameSession),
		stats = require(ReplicatedStorage.Simulator.MinigameStats),
		data = saves.get,
		push = function(player, kind, payload)
			(if kind == "result" then resultEvent else syncEvent):FireClient(player, payload)
		end,
		pay = function(player, data, reward)
			if reward.currency and (reward.amount or 0) > 0 then -- item rewards ride their game's grant
				economy:apply(
					player,
					data,
					{ currency = reward.currency, amount = reward.amount, reason = "minigame" }
				)
			end
		end,
		board = function(id, week) -- one OrderedDataStore a game a week: no reset job needed
			local key = `{id}_W{week}`
			weekly[key] = weekly[key]
				or Leaderboards.new(
					store(function()
						return DataStoreService:GetOrderedDataStore(`{Config.name}_MG_{key}`)
					end),
					{
						pageSize = 5,
						maxPages = 1,
						ttl = 60,
						now = os.clock,
					}
				)
			return weekly[key]
		end,
		defer = function(fn)
			task.spawn(fn)
		end,
		now = os.time,
		exit = function(player) -- leaving a run also leaves its unfinished tutorial attempt
			tutorials.leave(player)
		end,
	})
	remote("MinigameIntent", { "string(1,8)" }, function(player, _, what)
		hub.intent(player, what)
	end)
	Players.PlayerRemoving:Connect(hub.drop)
	return hub
end)()
if dive then
	dive.wire(tutorials)
end
if tangleApi then -- the guided first duel's result card; Again is a practice bot
	_minigameHub.register("tangle", {
		card = true,
		again = function(player)
			tangleApi.guide(player, workspace:GetServerTimeNow())
		end,
	})
end
if rings then -- the guided first trail scores rings passed and ends on the shared card
	rings.wire(tutorials, function(player, score)
		player:SetAttribute("RingPractice", nil)
		local data = saves.get(player)
		return data
			and require(ReplicatedStorage.Simulator.MinigameStats).record(data, {
				id = "rings",
				score = score,
				outcome = "done",
				spec = { stars = { 3, 4, 5 } },
			}, os.time())
	end, function(player, result)
		(remotes:FindFirstChild("MinigameResult") :: RemoteEvent):FireClient(player, result)
	end)
end

-- Starfall Catch (#1807): Go lands on the Starfall Bowl's moon-gate pad and starts a round on
-- the hub; the client draws drops from the seed and claims catches on MinigameCatch, which the
-- round checks against the schedule and the player's position in bowl space.
local starfall = (function()
	local template = ReplicatedStorage:FindFirstChild("StarfallArena")
	if not (template and template:FindFirstChild("Bowl") and Rules.minigames(Config).gust) then
		return nil
	end
	local Arena = require(script.StarfallArena)
	local bowl = Arena.build(
		{ Vector3 = Vector3, CFrame = CFrame, Enum = Enum, Instance = Instance },
		template.Bowl,
		workspace
	)
	local pivot, clock = bowl:GetPivot(), function()
		return workspace:GetServerTimeNow()
	end
	local StarfallRound = require(script.StarfallRound)
	local atlasParams: ((any, string) -> any)? = nil -- AtlasServer.params, set by wireAtlas
	local round = StarfallRound.new({
		Starfall = require(ReplicatedStorage.Simulator.Starfall),
		hub = _minigameHub,
		where = function(player)
			local root = player.Character and player.Character.PrimaryPart
			return if root then Arena.local_(pivot, root.Position) else nil
		end,
		touch = function(player)
			return player:GetAttribute("Touch") == true
		end,
		currency = Config.train.currency,
		seed = function()
			return Random.new():NextInteger(1, 2 ^ 30)
		end,
		atlas = function(player) -- a Sky Atlas level's round (#1756 E3), once wireAtlas runs
			return atlasParams and atlasParams(player, "gust")
		end,
		now = clock,
		exit = function(player) -- back to the train pad on the plaza
			local home = markers() and markers().cframe("TrainPad")
			if home and player.Character then
				player.Character:PivotTo(home + Vector3.new(0, 5, 0))
			end
		end,
		advance = function(player, event)
			return tutorials.advance(player, "gust", event)
		end,
	})
	remote("MinigameCatch", { "integer(1,999)" }, function(player, _, i)
		round.claim(player, i, clock())
	end)
	Players.PlayerRemoving:Connect(function(player)
		round.leave(player)
	end)
	task.spawn(function()
		local back = bowl:GetPivot() * CFrame.new(table.unpack(Arena.SPAWN)) + Vector3.new(0, 4, 0)
		while true do
			-- A round's finish reaches DataStores (the weekly board): one failure must not end
			-- every later round on this server, so a failed tick warns and the loop goes on.
			local ok, err = pcall(round.tick, clock())
			if not ok then
				warn("Starfall tick:", err)
			end
			for _, player in Players:GetPlayers() do -- off the island mid-round: back on the spawn
				local root = player.Character and player.Character.PrimaryPart
				if
					root
					-- Only Starfall's own players: any hub session here pulled racers out of
					-- the race to this spawn every half second (Persia, 12-29: "i seem to be
					-- in a loop here").
					and _minigameHub.game(player) == StarfallRound.ID
					and Arena.fell(Arena.local_(pivot, root.Position))
				then
					player.Character:PivotTo(back)
				end
			end
			task.wait(0.5)
		end
	end)
	return {
		start = round.start,
		now = clock,
		atlas = function(params) -- wireAtlas hands over AtlasServer's params(player, id)
			atlasParams = params
		end,
	}
end)()

-- Critter Defence (#1611): one shared run; DefenceServer wires the remotes and DefenceSync.
if Rules.minigames(Config).defence then
	defenceRun = require(script.DefenceServer).start({
		Config = Config,
		Rules = Rules,
		remotes = remotes,
		remote = remote,
		rbx = rbx,
		parent = workspace,
		-- The board's trees clone the map's Windy Cliffs tree mesh (#1893); nil keeps the
		-- part fallback (a place without the map).
		tree = World.treeMesh(workspace),
		saves = saves,
		economy = economy,
		inventory = inventory,
		tutorials = tutorials,
		held = function(player, uid)
			return trades.escrowed(player, uid)
		end,
	})
end

-- The Sovereign's Sky-Fortress raid (#981): RaidServer builds it, runs it and syncs RaidSync.
if spec.event and spec.event.raid then
	raidLive = require(script.RaidServer).start({
		Config = Config,
		Rules = Rules,
		rbx = rbx,
		remotes = remotes,
		remote = remote,
		saves = saves,
		economy = economy,
		gainOf = gainOf,
		progress = questProgress,
		analytics = analytics,
		tutorials = tutorials,
		hub = _minigameHub,
		phases = require(ReplicatedStorage.Simulator.RaidPhases),
		session = require(ReplicatedStorage.Simulator.MinigameSession),
	})
end

-- Sky Obby (#888): each zone's course ends at a chest on a per-player cooldown (server
-- clock, kept on the save); the pay runs through gainOf so every multiplier stacks.
for zoneId, chest in world.chests do
	chest.Touched:Connect(function(hit)
		local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		local data = player and saves.get(player)
		if data and Rules.obbyLeft(data, Config, zoneId, os.time()) <= 0 then
			data.obby = data.obby or {}
			data.obby[zoneId] = os.time()
			local gain = gainOf(player, data) * Rules.obbyReward(Config)
			economy:apply(
				player,
				data,
				{ currency = Config.train.currency, amount = gain, reason = "Gameplay" }
			)
			rush.earned(player, gain, os.time())
			questProgress(player, data, "earn", gain)
		end
	end)
end
-- Which of those chests each player could claim now, for the client's glow (#1143): the
-- cooldown stays the server's; ObbyReady only names the zones, once a second. The same
-- tick marks who's standing on a course — the climb is the obby's session (#1800), so the
-- plaza HUD hides for it the way it hides for Defence's island.
task.spawn(function()
	local Glow, zones = require(ReplicatedStorage.Simulator.Glow), {}
	local session = require(ReplicatedStorage.Simulator.MinigameSession)
	local courses = {}
	for zone, chest in world.chests do
		local cf, size = chest.Parent:GetBoundingBox()
		table.insert(zones, zone)
		table.insert(courses, { centre = cf.Position, size = size })
	end
	while #zones > 0 do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			player:SetAttribute("ObbyReady", data and Glow.ready(zones, function(zone)
				return Rules.obbyLeft(data, Config, zone, os.time())
			end))
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			ObbySession.mark(session, courses, player, root and root.Position)
		end
	end
end)
-- Patchwork Climb's run (#1800 O2): session bounds over each zone's SkyObby course —
-- Step{k} touches count in order, the ObbyChest finishes, falls/walk-offs/drops end it —
-- and the ObbySync push that feeds the Game-layer ObbyHud.
if Rules.minigames(Config).obby then
	local obbySync = Instance.new("RemoteEvent")
	obbySync.Name, obbySync.Parent = "ObbySync", remotes
	local MinigameSession = require(ReplicatedStorage.Simulator.MinigameSession)
	local MinigameStats = require(ReplicatedStorage.Simulator.MinigameStats)
	local function courseOf(zone: string): any?
		local chest = world.chests[zone]
		return chest and chest.Parent
	end
	local obby = require(script.Obby).new({
		session = MinigameSession,
		atlas = function(player) -- a Sky Atlas obby level (#1756 E3): par and the goal check
			return _minigameHub.params(player, "obby")
		end,
		report = function(player, run)
			_minigameHub.report(player, "obby", run)
		end,
		send = function(player, state)
			obbySync:FireClient(player, state)
		end,
		now = os.clock,
		at = function(player)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return root and (root :: BasePart).Position
		end,
		course = courseOf,
		stage = function(zone)
			return table.find(zoneIds, zone) or 1
		end,
		steps = function(zone)
			local n, course = 0, courseOf(zone)
			for _, part in if course then course:GetChildren() else {} do
				if part.Name:match("^Step%d+$") then
					n += 1
				end
			end
			return n
		end,
		tutorial = tutorials,
		record = function(player, result)
			local data = saves.get(player)
			return data and MinigameStats.record(data, result, os.time())
		end,
	})
	for zone, chest in world.chests do
		for _, part in chest.Parent:GetChildren() do
			local k = tonumber(part.Name:match("^Step(%d+)$"))
			if k and part:IsA("BasePart") then
				part.Touched:Connect(function(hit)
					local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
					if player then
						obby.step(player, zone, k)
					end
				end)
			end
		end
		chest.Touched:Connect(function(hit)
			local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				obby.chest(player, zone)
			end
		end)
	end
	Players.PlayerRemoving:Connect(obby.leave)
	task.spawn(function() -- the run clock and the bounds check, once a second
		while true do
			obby.tick()
			task.wait(1)
		end
	end)
end
(function() -- the IIFE keeps this block's locals out of the chunk's register budget
	-- Kite Race (#1756 R2, #1862): the pad is Ready — a 15 s lobby, bots fill to four, the
	-- 3-2-1 starts the run on the first track's tube. RaceLoop owns progress/draft/meter,
	-- RaceBoost spends a burst through the round, RaceSpeed attributes carry the glide
	-- multiplier, and finishers place for gems plus the track's best-time ghost. The sync
	-- rides MinigameHub (id "race") for the R3 HUD modules and the card's Again / Leave.
	local RaceBot = require(ReplicatedStorage.Simulator.RaceBot)
	local RaceLoop = require(ReplicatedStorage.Simulator.RaceLoop)
	local RaceGhost = require(ReplicatedStorage.Simulator.RaceGhost)
	local RaceSync = require(ReplicatedStorage.Simulator.RaceSync)
	local RaceTrack = require(ReplicatedStorage.Simulator.RaceTrack)
	local RaceTrackGen = require(ReplicatedStorage.Simulator.RaceTrackGen)
	local RaceRound = require(script.RaceRound)
	if Rules.minigames(Config).race then
		local games = world.root:FindFirstChild("Minigames")
		if not games then
			games = Instance.new("Model")
			games.Name, games.Parent = "Minigames", world.root
		end
		local raceMeshes = ReplicatedStorage:FindFirstChild("RaceMeshes") -- nil outside Kite Rush
		local course = World.race(Config, MapKit, rbx, games, raceMeshes)
		course.model:PivotTo(arcade * course.model:GetPivot())
		course.origin = arcade * course.origin
		-- RaceTrack.origin: the tube's frame, shared with RaceFly and RaceCourse (#1756:
		-- world studs, so the arcade shift above doesn't move it).
		local origin = RaceTrack.origin(course.pad, CFrame)
		local track: any, len, trackN = nil, 0, 1 -- the round's track (RaceRound's choose)
		local function use(n: number): any
			local src = RaceTrackGen.get(n)
			track, trackN = table.clone(src), n
			track.points = {}
			for i, p in src.points do
				-- RaceTracks points are { x, y, z } tables (RaceTrack's maths), not Vector3s
				local w = origin * Vector3.new(p.x, p.y, p.z)
				track.points[i] = { x = w.X, y = w.Y, z = w.Z }
			end
			len = RaceTrack.length(track)
			return track
		end
		use(1)
		local prizes = Rules.racePrizes(Config)
		local seeded = Random.new(math.floor(os.clock() * 1000))
		local roll = function()
			return seeded:NextNumber()
		end
		local lastM: { [Player]: number } = {} -- RaceSpeed attribute dedup (10 Hz writes otherwise)
		local lastPos: { [Player]: any } = {} -- the path's plausibility anchor (#1902 R8)
		local round = RaceRound.new({
			S = RaceTrack,
			track = track,
			choose = function(player) -- the first ready picks: Track of the Day, else the newest
				local day = os.time() // 86400
				return use(
					if RaceTrackGen.ROTATE then RaceTrackGen.pick(saves.get(player), day) else 1
				)
			end,
			hub = _minigameHub,
			start = function(lobby) -- join readied players, top the field up with seeded bots
				local loop, racers = RaceLoop.new(RaceTrack, track), {}
				for player in lobby do
					table.insert(racers, player)
					loop.join(player)
					lastPos[player] = nil -- a fresh round re-anchors the path bound
					player:SetAttribute("RaceLap", 1)
					player:SetAttribute("RaceNext", 1)
				end
				if #racers == 1 and tutorials.active(racers[1], "race") then
					-- A guided first run: a leading ghost sets the pace and the meter
					-- comes charged so Tap to boost is one tap; bots fill behind it.
					local ghost = RaceBot.new(function()
						return 1
					end, "Ghost")
					table.insert(racers, ghost)
					loop.join(ghost, ghost)
					loop.racer(racers[1]).meter = 1
				end
				for i = 1, RaceRound.RACERS - #racers do
					local bot = RaceBot.new(roll, RaceBot.NAMES[i])
					table.insert(racers, bot)
					loop.join(bot, bot)
				end
				return { loop = loop, racers = racers }
			end,
			pos = function(id, r, now, dt) -- bots ride the spline, players report their root
				if r.bot then
					return RaceBot.step(r.bot, RaceTrack, track, len, now, dt, roll)
				end
				local root = id.Character and id.Character:FindFirstChild("HumanoidRootPart")
				if not root then
					return nil
				end
				-- Return the {x,y,z} the scorers read (a Vector3's .x is nil, which froze
				-- progress) bound to the fastest legal glide — boost x draft on SPEED —
				-- so a teleport can never buy a ring (#1902 R8).
				local at = root.Position
				local bound = RaceTrack.bound(
					lastPos[id],
					{ x = at.X, y = at.Y, z = at.Z },
					RaceTrack.speedOf(track) * 2 * math.max(dt, 0.05)
				)
				lastPos[id] = bound
				return bound
			end,
			speed = function(player, m)
				if lastM[player] ~= m then
					lastM[player] = m
					player:SetAttribute("RaceSpeed", m)
				end
			end,
			prog = function(player, run) -- server progress truth on every pass (#1902 R14)
				player:SetAttribute("RaceLap", run.lap)
				player:SetAttribute("RaceNext", run.next)
			end,
			sync = function(lobby, field, phase, extra)
				local loop = field and field.loop
				for player in lobby do
					_minigameHub.phase(
						player,
						"race",
						phase,
						RaceSync.fields(
							loop,
							track.id,
							field and #field.racers or 0,
							loop and loop.racer(player),
							extra
						)
					)
				end
			end,
			solo = function(player)
				return tutorials.active(player, "race")
			end,
			tutorial = function(player, event)
				tutorials.advance(player, "race", event)
			end,
			finish = function(player, run) -- ghost gap, gems by place, and the card fields
				tutorials.finish(player, "race") -- finishing a race flags its guided run
				-- A capped-out run never writes the track's best (#1902 R5: the cap's DNF).
				local gap = if run.dnf
					then nil
					else RaceGhost.write(saves.get(player), track.id, run.time)
				local data, day = saves.get(player), os.time() // 86400
				if data and not run.dnf and trackN == RaceTrackGen.daily(day) then
					data.raceDaily = day -- today's Track of the Day is flown: pick moves on
				end
				local missed = RaceTrack.CHECKPOINTS * RaceTrack.LAPS - run.rings
				_minigameHub.finish(player, "race", {
					score = RaceRound.RACERS + 1 - run.place,
					outcome = if run.dnf then "dnf" elseif run.place == 1 then "win" else "loss",
					rewards = if prizes.prizes[run.place]
						then {
							{ currency = prizes.currency, amount = prizes.prizes[run.place] },
						}
						else {},
				})
				return {
					place = run.place,
					time = run.time,
					gap = gap,
					standings = run.standings,
					-- The paid podium prize, so the card can draw what it granted
					-- (#1862). Only when a currency is configured — the hub skips a
					-- reward it can't pay, and the card must not lie about one.
					reward = if prizes.currency and prizes.prizes[run.place]
						then { amount = prizes.prizes[run.place], currency = prizes.currency }
						else nil,
					tip = if run.dnf
						then "ran out of time"
						elseif missed > 0 then missed .. " rings missed"
						else "",
				}
			end,
		})
		_minigameHub.register("race", {
			again = function(player)
				round.ready(player, os.clock())
			end,
			leave = function(player)
				round.leave(player)
			end,
		})
		course.pad.Touched:Connect(function(hit)
			local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				tutorials.enter(player, "race") -- a first entry locks the guided run
				round.ready(player, os.clock())
			end
		end)
		remote("RaceBoost", {}, function(player)
			round.boost(player, os.clock())
		end)
		for _, name in { "RaceSync", "RaceSteer" } do -- legacy shims: old clients WaitForChild these
			local legacy = Instance.new("RemoteEvent")
			legacy.Name, legacy.Parent = name, remotes
		end
		Players.PlayerRemoving:Connect(function(player)
			round.leave(player)
			lastM[player] = nil
		end)
		task.spawn(function()
			local last = os.clock()
			while true do
				local now = os.clock()
				-- A throw inside tick would kill the loop and strand the phase at
				-- "racing" forever (#1902 R6): warn and keep ticking, like Starfall.
				local ok, err = pcall(round.tick, now, now - last)
				if not ok then
					warn("Race tick:", err)
				end
				last = now
				task.wait(0.1)
			end
		end)
	end
end)()

-- Gust Catch (#888): each shared-clock window hangs a star field by the plaza; a touched
-- star pays through gainOf (every multiplier stacks) and the window totals feed the
-- topGustStars leaderboard — the server owns counts, payout and the board.
local gustBoard
if Rules.minigames(Config).gust then
	local catchSync = Instance.new("RemoteEvent")
	catchSync.Name, catchSync.Parent = "CatchSync", remotes
	local games = world.root:FindFirstChild("Minigames")
	if not games then
		games = Instance.new("Model")
		games.Name, games.Parent = "Minigames", world.root
	end
	local field = Instance.new("Folder")
	field.Name, field.Parent = "GustCatch", games
	gustBoard = Leaderboards.new(
		store(function()
			return DataStoreService:GetOrderedDataStore(`{Config.name}_GustStars`)
		end),
		{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
	)
	local catch -- forward-declared: the open handler below collects through it
	catch = Catch.new(Config, Rules, {
		open = function(stars)
			for _, star in World.stars(Config, MapKit, rbx, field, stars, os.time()) do
				star.Touched:Connect(function(hit)
					local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
					if player and catch.collect(player, star, os.time()) then
						star:Destroy()
					end
				end)
			end
		end,
		sweep = function()
			field:ClearAllChildren()
		end,
		pay = function(player)
			local data = saves.get(player)
			if data then
				local gain = gainOf(player, data) * Rules.starPay(Config)
				economy:apply(
					player,
					data,
					{ currency = Config.train.currency, amount = gain, reason = "Gameplay" }
				)
				rush.earned(player, gain, os.time())
				questProgress(player, data, "earn", gain)
			end
		end,
		finish = function(caught)
			for player, count in caught do
				local data = saves.get(player)
				if data and count > 0 then
					data.gustStars = (data.gustStars or 0) + count
					gustBoard.submit(player.UserId, data.gustStars)
				end
			end
		end,
		publish = function(player, state)
			catchSync:FireClient(player, state)
		end,
		-- The window's end card (#1756 bug 5): stars caught is the score.
		record = function(player, score)
			local data = saves.get(player)
			return data
				and require(ReplicatedStorage.Simulator.MinigameStats).record(data, {
					id = "gust",
					score = score,
					outcome = "done",
					spec = { stars = { 15, 30, 60 } },
				}, os.time())
		end,
		send = function(player, result)
			result.go = "gust"; -- the card's Again travels to the catch pad (GoMinigame)
			(remotes:FindFirstChild("MinigameResult") :: RemoteEvent):FireClient(player, result)
		end,
	})
	Players.PlayerRemoving:Connect(function(player)
		catch.leave(player)
	end)
	task.spawn(function()
		while true do
			catch.tick(os.time())
			task.wait(1)
		end
	end)
end

-- Global rebirth leaderboard (show-off goal): scores are written by the server on rebirth,
-- on leave and through Milestones when a moment marks; the client panel pulls pages
-- through the guarded LeaderboardRequest remote (#324).
local board = Leaderboards.new(
	store(function()
		return DataStoreService:GetOrderedDataStore(`{Config.name}_Rebirths`)
	end),
	{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
)
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
end
-- Hub leaderboards (#1210): Top Breeze, Most Rebirths and Best Combo, written once a minute
-- when they grow and on leave; the panel's Global and Friends tabs read them cached.
hubBoards = require(script.HubLeaderboards).new({
	logic = require(ReplicatedStorage.Simulator.HubBoards),
	Leaderboards = Leaderboards,
	open = function(id)
		return store(function()
			return DataStoreService:GetOrderedDataStore(`{Config.name}_{id}`)
		end)
	end,
	existing = { topRebirths = board },
	currency = Config.train.currency,
	window = Rules.COMBO.window,
	data = saves.get,
	friendsOf = function(userId)
		local ids = {}
		for _, friend in Players:GetFriendsAsync(userId):GetCurrentPage() do
			table.insert(ids, friend.Id)
		end
		return ids
	end,
	infos = function(ids)
		return game:GetService("UserService"):GetUserInfosByUserIdsAsync(ids)
	end,
	analytics = analytics,
	now = os.clock,
	wait = task.wait,
})
Leaderboards.serve(remotes, {
	topRebirths = board,
	topGustStars = gustBoard,
	topBreeze = hubBoards.boards.topBreeze,
	topCombo = hubBoards.boards.topCombo,
}, hubBoards.serve)
task.spawn(function()
	while true do
		task.wait(require(ReplicatedStorage.Simulator.HubBoards).SAVE_EVERY)
		hubBoards.pass(Players:GetPlayers())
	end
end)

-- MEGA HURRICANE (#888): the storm clock publishes HurricaneAt/HurricaneEnds; a storm lifts
-- everyone, adds its boost in gainOf and floats storm eggs over the spawn pad. A storm egg is
-- a free hatch of the player's best open egg at extra luck; a Robux product can start the
-- storm, so it is a paid random item: a restricted player gets Breeze instead.
local hurricane: any = Rules.hurricane(Config)
if hurricane then
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Hurricane", world.root
	local over: CFrame = spawnAt or CFrame.new()
	local floating, held = {}, {}
	local eggDeps = {
		restricted = function(player)
			return policy.restricted(player)
		end,
		breeze = function(player, data)
			local gain = gainOf(player, data) * Rules.STORM_EGG_TRAINS
			local grant = { currency = Config.train.currency, amount = gain, reason = "Gameplay" }
			if not economy:apply(player, data, grant) then
				return false
			end
			rush.earned(player, gain, os.time())
			questProgress(player, data, "earn", gain)
			return true
		end,
		hatch = function(player, data)
			local egg = Rules.eggFor(Config, Rules.bestZone(Config, data), function(zoneId)
				return Rules.isUnlocked(Config, data, zoneId)
			end)
			return buy(player, data, false, nil, egg.id, hurricane.luck)
		end,
		near = function(player, egg) -- the server's own check, never the touch alone
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			return root ~= nil and (root.Position - egg.Position).Magnitude <= 12
		end,
	}
	storm = Hurricane.new(Config, Rules, {
		roll = function()
			return rng:NextNumber()
		end,
		publish = function(at, ends)
			workspace:SetAttribute("HurricaneAt", at)
			workspace:SetAttribute("HurricaneEnds", ends)
		end,
		start = function()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				if character and character:FindFirstChild("HumanoidRootPart") then
					character:PivotTo(character:GetPivot() + Vector3.new(0, hurricane.lift, 0))
				end
			end
			floating, held = Hurricane.eggs(rbx, folder, over, hurricane.eggs, hurricane.lift), {}
			for _, egg in floating do
				egg.Touched:Connect(function(hit)
					local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
					local data = player and saves.get(player)
					if data then
						Hurricane.collect(egg, player, data, eggDeps, held)
					end
				end)
			end
		end,
		finish = function()
			folder:ClearAllChildren()
			floating = {}
		end,
	}, os.time())
	task.spawn(function()
		while true do
			storm.tick(os.time())
			if storm.on then -- the eggs sink toward the pad over the storm
				Hurricane.drift(
					rbx,
					floating,
					over,
					hurricane.lift,
					hurricane.lasts,
					os.time() - storm.at()
				)
			end
			task.wait(1)
		end
	end)
end

-- Spawn boards (#888): the friend sign, the next-update countdown and the rebirth board's
-- top-3 statues around the spawn centre. The countdown ticks each second, statues each minute.
if spawnAt then
	local boards = SpawnBoards.build(Config, Rules, rbx, spawnHome, spawnAt)
	local paperBoards = require(script.HubBoardsWorld) -- the hub's paper leaderboards (#1210)
	local theme, hubLogic = require(ReplicatedStorage.Simulator.Theme), hubBoards.logic
	local shown = paperBoards.build(rbx, theme, hubLogic, spawnHome, spawnAt)
	local update = Rules.nextUpdate(Config)
	workspace:SetAttribute("NextUpdateAt", update and update.at)
	workspace:SetAttribute("NextUpdateEvent", update and update.eventId)
	local statueDeps = {
		rbx = rbx,
		pivot = function(model, at)
			model:PivotTo(at)
		end,
		avatar = function(userId) -- always R15 (AGENTS.md), whatever rig the user picked
			local ok, model = pcall(function()
				local look = Players:GetHumanoidDescriptionFromUserId(userId)
				return Players:CreateHumanoidModelFromDescription(look, Enum.HumanoidRigType.R15)
			end)
			return if ok then model else nil
		end,
		name = function(userId)
			local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
			return if ok then name else nil
		end,
		feet = function(model)
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local root = model:FindFirstChild("HumanoidRootPart")
			return if humanoid and root
				then humanoid.HipHeight + root.Size.Y / 2
				else model:GetExtentsSize().Y / 2
		end,
	}
	local refreshing = false -- one refresh at a time: a slow lookup never races the next
	task.spawn(function()
		local seconds = 0
		while true do
			SpawnBoards.tick(Config, Rules, boards, os.time())
			if seconds % 60 == 0 then
				if not refreshing then
					refreshing = true
					task.spawn(function() -- the board read and avatar loads yield
						pcall(SpawnBoards.statues, Rules, boards, board.top(1), statueDeps)
						local abbreviate = Rules.abbreviate
						pcall(
							paperBoards.refresh,
							rbx,
							theme,
							hubLogic,
							shown,
							hubBoards,
							abbreviate
						)
						refreshing = false
					end)
				end
			end
			seconds += 1
			task.wait(1)
		end
	end)
end

-- Badges award on marked moments (#324); badgeId is a placeholder until publish creates it.
local badgeIds: { [string]: number } = {}
local badgeDefs: { any } = Config.badges or {}
for _, badge in badgeDefs do
	badgeIds[badge.id] = badge.badgeId or 0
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
	leaderboards = { topRebirths = board },
})
-- Achievement toasts (#1201): the 1 Hz loop below stamps new feats; the client only shows them.
require(script.Unlocks).start({
	config = Config,
	remotes = remotes,
	analytics = analytics,
	open = function(data, zoneId)
		return Rules.isUnlocked(Config, data, zoneId)
	end,
})

remote("Upgrade", {}, function(player, data)
	if Rules.buyUpgrade(Config, economy, player, data) then
		onboarding.did(player, "Upgrade")
		analytics.custom(player, "LevelUp", data.upgrade)
		if (data.hatched or 0) > 0 then -- hatched before upgrading: never ask for it again
			onboarding.did(player, "HatchEgg")
		end
	end
end)

-- Perk tree (#1179): the intent names the node, so a repeated tap never buys the next one;
-- PerkTree.buy checks it is open and charges the spec's currency.
do -- scoped: frees top-level local registers (Luau allows 200)
	local perkIds = {}
	for _, node in PerkTree.nodes(Config) do
		table.insert(perkIds, node.id)
	end
	remote("BuyPerk", { Validate.oneOf(perkIds) }, function(player, data, id)
		local node = PerkTree.node(Config, id) :: PerkTree.Node
		local cost = PerkTree.cost(node, PerkTree.level(data, node))
		if PerkTree.buy(Config, economy, player, data, id) then
			local currency, level = (Config :: any).perkTree.currency, PerkTree.level(data, node)
			player:SetAttribute(`Perk_{id}`, level)
			analytics.economy(
				player,
				"Sink",
				currency,
				cost,
				economy:balance(data, currency),
				"PerkTree",
				id
			)
			analytics.custom(player, "PerkBought", level)
		end
	end)
end

remote("Rebirth", {}, function(player, data)
	if Rebirth.perform(Config.rebirth, economy, player, data) then
		data.rebirths += Rules.rebirthExtra(data, perkOf(player, "rebirthGain")) -- Rebirth Rocket
		questProgress(player, data, "rebirth", 1)
		data.upgrade = 0 -- upgrades restart each rebirth; the rebirth bonus stays
		task.spawn(board.submit, player.UserId, data.rebirths)
		-- zones stay bought, so the player keeps training in the zone they stand in (#793)
		moments.mark("rebirth", nil, player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then -- the rebirth ascension (#1216)
			cinema.play({ player }, "rebirth", (root :: BasePart).Position)
		end
		analytics.custom(player, "Rebirth", data.rebirths)
		analytics.onboarding(player, "FirstRebirth")
		require(script.Funnel).step(analytics, player, data, "FunnelRebirth")
	end
end)
do -- the right-hand action stack's tap analytics (#1206): logged, throttled, nothing granted
	local taps = require(script.StackTaps).new({
		analytics = analytics,
		order = require(ReplicatedStorage.Simulator.ActionStack).ORDER,
		clock = os.clock,
		ready = function(data) -- the server's own save, never the tap
			local cost = Rebirth.cost(Config.rebirth, data.rebirths or 0)
			return economy:canAfford(data, Config.rebirth.currency, cost)
		end,
		zoneReady = function(data) -- the first locked zone, by Rules.unlockZone's own checks
			for _, zone in Config.zones do
				if not Rules.isUnlocked(Config, data, zone.id) then
					return (data.rebirths or 0) >= (zone.rebirths or 0)
						and economy:canAfford(data, Config.train.currency, zone.cost)
				end
			end
			return false
		end,
	})
	remote("StackTap", { "enum(rebirth|quests|journey|zonebar)" }, taps.tap)
	Players.PlayerRemoving:Connect(taps.leave)
end
do -- gamepad navigation's analytics (#1195): logged, throttled, nothing granted
	local pads = require(script.PadTaps).new({ analytics = analytics, clock = os.clock })
	remote("PadNav", { "enum(open|back)" }, pads.tap)
	Players.PlayerRemoving:Connect(pads.leave)
end
do -- the HUD minimap (#1200): zone pads for its borders, and a once-a-session shown log
	local MapPins = require(script.MapPins)
	MapPins.publish(world.pads, workspace, Vector3)
	local pins = MapPins.new(analytics)
	remote("MiniMapShown", { "enum(card|strip)" }, pins.shown)
	Players.PlayerRemoving:Connect(pins.leave)
end
do -- the Minigames panel's Go (#1562): the server picks the spot; it never reads the client's
	local GoMinigame = require(script.GoMinigame)
	-- The asking player's save and position: the obby's chest is the nearest one in a zone that
	-- save unlocked (zoneOf goes stale after a dive lands on the hub), never a locked zone's.
	local asker: any = {}
	local scene = {
		find = function(name: string): any?
			local best, gap = nil, math.huge
			for _, item in workspace:GetDescendants() do
				if item.Name ~= name or Players:GetPlayerFromCharacter(item) then
					continue -- a player may share a pad's name; their character is never the pad
				elseif name ~= Rules.OBBY.chest then
					return item
				elseif asker.data and item:IsA("BasePart") then
					local zone, d = item:GetAttribute("Zone"), (item.Position - asker.at).Magnitude
					if zone and Rules.isUnlocked(Config, asker.data, zone) and d < gap then
						best, gap = item, d
					end
				end
			end
			return best
		end,
		tagged = function(tag: string): any?
			return CollectionService:GetTagged(tag)[1]
		end,
		marker = function(name: string): any?
			return markers() and markers().cframe(name)
		end,
	}
	local go = GoMinigame.new({
		config = Config,
		list = require(ReplicatedStorage.Simulator.MinigameList),
		state = function()
			return { placeId = game.PlaceId, hurricaneAt = workspace:GetAttribute("HurricaneAt") }
		end,
		locked = function(id, player) -- Storm Peak's jump pad stays behind the peak's own unlock
			local data, from = saves.get(player), ((Config :: any).dive or {}).from
			return if id == "dive"
					and from
					and not (data and Rules.isUnlocked(Config, data, from))
				then from
				else nil
		end,
		spot = function(id, player)
			local data = saves.get(player)
			local root = player.Character and player.Character.PrimaryPart
			asker = { data = data, at = if root then root.Position else Vector3.zero }
			local pad = GoMinigame.spot(id, scene)
			return pad and CFrame.new(pad.Position + Vector3.new(0, 5, 0)) -- just over its top
		end,
		move = function(player, cframe)
			local character = player.Character
			if not (character and character.PrimaryPart) then
				return false
			end
			character:PivotTo(cframe)
			return true
		end,
		places = { dune = Rules.eventPlaceId(Config, "dune"), afk = afkPlaceId },
		teleport = teleport,
		entered = function(player, id) -- a first entry's tutorial; its game starts guided
			local first = tutorials.enter(player, id)
			if id == "gust" and starfall then
				starfall.start(player, starfall.now(), first)
			elseif id == "defence" and defenceRun then
				defenceRun.joinRun(player) -- the Go joins the run, no second prompt press
			elseif id == "tangle" and first and tangleApi then
				tangleApi.guide(player, workspace:GetServerTimeNow())
			end
		end,
	})
	local reply = Instance.new("RemoteEvent") -- every Go's answer (#1756 C1): ok, or why not
	reply.Name, reply.Parent = "GoReply", remotes
	remote("GoMinigame", { "string(1,16)" }, function(player, _, id)
		local _, _, answer = go.go(player, id, os.time())
		reply:FireClient(player, answer)
	end)
	-- The Sky Atlas (#1756 E2): AtlasPlay starts a level through this Go; the hub hands each
	-- finished run to AtlasServer (goal, pay, AtlasSync { at, stars, result? }). A function of
	-- its own so its locals take no registers from the main chunk (Luau allows 200).
	local function wireAtlas()
		local sync = Instance.new("RemoteEvent")
		sync.Name, sync.Parent = "AtlasSync", remotes
		local AtlasServer = require(script.AtlasServer)
		local server = AtlasServer.new({
			atlas = require(ReplicatedStorage.Simulator.AtlasEpisodes).new((Config :: any).atlas),
			data = saves.get,
			go = function(player, id) -- an Atlas level's Play goes the same way, toast and all
				local ok, _, answer = go.go(player, id, os.time())
				reply:FireClient(player, answer)
				return ok, answer
			end,
			pay = function(player, data, trains)
				local amount = math.floor(trains * gainOf(player, data))
				economy:apply(
					player,
					data,
					{ currency = Config.train.currency, amount = amount, reason = "atlas" }
				)
			end,
			push = function(player, payload)
				sync:FireClient(player, payload)
			end,
			now = os.time,
		})
		_minigameHub.onFinish(server.finished, server.params)
		if starfall then -- a Starfall round plays a pending level's seed and difficulty (E3)
			starfall.atlas(server.params)
		end
		remote("AtlasPlay", { "integer(1,10000000)" }, function(player, _, n)
			server.start(player, n)
		end)
		remote("AtlasHello", {}, function(player, data) -- the map's first paint
			local state = AtlasServer.state(data)
			sync:FireClient(player, { at = state.at, stars = state.stars })
		end)
		Players.PlayerRemoving:Connect(server.leave)
	end
	wireAtlas()
	Players.PlayerRemoving:Connect(go.leave)
end

-- Pays a quest or journey reward: a currency amount, or a boost's minutes from now.
local function payReward(player: Player, data: any, reward: any, reason: string)
	if reward.currency then
		economy:apply(
			player,
			data,
			{ currency = reward.currency, amount = reward.amount or 0, reason = reason }
		)
	elseif reward.boost then
		data.questBoosts = data.questBoosts or {}
		data.questBoosts[reward.boost] = os.time() + (reward.minutes or 0) * 60
	end
end

-- A finished pick pays its reward exactly once; unfinished or unknown ids pay nothing.
remote("ClaimQuest", { "string(1,40)" }, function(player, data, id)
	local reward = data.quests and Quests.claim(data, id)
	if not reward then
		return
	end
	payReward(player, data, reward, "Quest")
	questsDirty[player] = true
	-- The quest board's funnel (#1180): how deep into each period's quests players claim.
	local span, count = require(ReplicatedStorage.Simulator.QuestBoard).claimedIn(data.quests, id)
	if span == "daily" then
		analytics.custom(player, "DailyQuestClaimed", count)
	elseif span == "weekly" then
		analytics.custom(player, "WeeklyQuestClaimed", count)
	end
end)

-- The next Sky Journey node pays once it is reached; nodes are claimed in order.
if Config.journey then
	remote("ClaimJourney", {}, function(player, data)
		local node, reward = SkyJourney.claim(Config.journey, data)
		if node then
			payReward(player, data, reward, "Journey")
			journeySync:FireClient(player, data.journey)
		end
	end)
end

-- A Tempest step's spec reward lands once: currency, a banked Heroic hatch (data.eventHatches,
-- spent by the event egg's hatch remote), a saved title/hat mirrored to attributes, or a
-- {mult, minutes} boost on the claimed-boost breeze stack (+mult-1 while it lasts).
local function payEventReward(player: Player, data: any, reward: any)
	if reward.currency then
		economy:apply(
			player,
			data,
			{ currency = reward.currency, amount = reward.amount or 0, reason = "Event" }
		)
	end
	if reward.hatch then
		data.eventHatches = (data.eventHatches or 0) + reward.hatch
	end
	if reward.title then
		data.eventTitle = reward.title
		player:SetAttribute("EventTitle", reward.title)
	end
	if reward.hat then
		data.eventHat = reward.hat
		player:SetAttribute("EventHat", reward.hat)
	end
	if reward.boost then
		data.questBoosts = data.questBoosts or {}
		data.questBoosts.breeze = os.time() + (reward.boost.minutes or 0) * 60
	end
end

if Config.event then
	remote("ClaimEventQuest", { "string(1,40)" }, function(player, data, id)
		local reward = EventQuests.claim(Config, data, id)
		if reward then
			payEventReward(player, data, reward)
			eventQuestSync:FireClient(player, EventQuests.state(Config, data))
		end
	end)
end

-- Event kites (#981): BuyEventKite(id) spends earned event currency only while the event runs;
-- EquipEventKite(id or nil) flies an owned one, kept after the event, mirrored to EventKite.
if #EventKites.list(Config) > 0 then
	remote("BuyEventKite", { "string(1,40)" }, function(player, data, id)
		local on = Rules.event(Config, os.time(), game.PlaceId)
		if EventKites.buy(Config, economy, player, data, id, on) then
			player:SetAttribute("EventKites", EventKites.owned(Config, data))
		end
	end)
	remote("EquipEventKite", { "string(1,40)?" }, function(player, data, id)
		if EventKites.equip(Config, data, id) then
			player:SetAttribute("EventKite", data.eventKite)
			local index = 0 -- the kite's place in EventKites.all; 0 for back to the tier kite
			for i, kite in EventKites.all(Config) do
				index = if kite.id == id then i else index
			end
			analytics.custom(player, "KiteEquipped", index)
		end
	end)
end

-- The Kite Locker (#1191): opening it is a funnel step, counted only (rate-limited).
remote("KiteLockerOpen", {}, function(player)
	analytics.custom(player, "KiteLockerOpened", 1)
end)

-- Playtime gifts (#888): ClaimGift(slot) pays an open slot of this session's grid once;
-- GiftSync sends Gifts.view on join and after each claim, mirrored to the GiftsStarted and
-- GiftsClaimed attributes for a client that starts listening late (the HUD counts down).
local gifts: any = nil
if #Rules.gifts(Config) > 0 then
	local giftSync = Instance.new("RemoteEvent")
	giftSync.Name, giftSync.Parent = "GiftSync", remotes
	local giftPay = {
		economy = economy,
		inventory = inventory,
		currency = Config.train.currency,
		now = os.time,
		gain = function(player, data)
			return gainOf(player, data)
		end,
		progress = questProgress,
		spin = function(player, data) -- today's day, not the day this server started
			Rules.actions(Config, spinDay).extraSpin(player, data, nil)
			player:SetAttribute("SpinLeft", DailySpin.left(data, spinDay(), spinNeeds(data)) or -1)
		end,
		synced = function(player, data)
			inventorySync:FireClient(player, data.inventory)
		end,
	}
	gifts = Gifts.new(Config, Rules, {
		now = function()
			return workspace:GetServerTimeNow()
		end,
		publish = function(player, view)
			giftSync:FireClient(player, view)
			player:SetAttribute("GiftsStarted", view.started)
			player:SetAttribute("GiftsClaimed", table.concat(view.claimed, ","))
		end,
		pay = function(player, reward)
			local data = saves.get(player)
			return data ~= nil and Gifts.pay(giftPay, player, data, reward)
		end,
	})
	remote("ClaimGift", { `integer(1,{#Rules.gifts(Config)})` }, function(player, _, slot)
		gifts.claim(player, slot)
	end)
end

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if not data then
		return
	end
	Trades.recover(inventory, data) -- a trade a crash cut short finishes the same on both sides
	analytics.joined(player)
	require(script.Funnel).step(analytics, player, data, "FunnelJoined")
	-- The funnel's first minigame (#1756): the MinigameSession attribute marks a run's start.
	local minigames = require(ReplicatedStorage.Simulator.MinigameSession)
	player:GetAttributeChangedSignal(minigames.ATTR):Connect(function()
		local save = saves.get(player)
		if save and minigames.active(player) then
			require(script.Funnel).step(analytics, player, save, "FunnelMinigame")
		end
	end)
	local now = os.time()
	local returning = data.rebirths > 0
		or (data.upgrade or 0) > 0
		or (data.lastSeen or 0) > 0
		or inventory:count(data) > 0
		or economy:balance(data, Config.train.currency) > 0
	local awayGap = (data.lastSeen or 0) > 0 and (now - data.lastSeen) >= Rules.OFFLINE.min
	local tour = if returning
			and awayGap
			and type(data.tour) == "number"
			and data.tour <= #Tour.steps(Config)
		then nil
		else data.tour
	onboarding.start(player, returning, tour)
	require(script.Cutscenes).publish(player, data, returning)
	tutorials.publish(player)
	player:SetAttribute("RingPractice", Config.rings and not tutorials.done(player, "rings") or nil)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name = currency
		value.Value = economy:balance(data, currency)
		value.Parent = stats
	end
	stats.Parent = player
	inventorySync:FireClient(player, data.inventory)
	accessibility.push(player)
	player.CharacterAdded:Connect(function(character)
		-- A respawn lands on the hub spawn, so the zone (and the map's marker, #1181) resets.
		zoneOf[player] = nil
		player:SetAttribute("Zone", nil)
		character:WaitForChild("HumanoidRootPart", 10)
		showPets(player, data)
	end)
	showPets(player, data)
	-- Return hooks on join: offline earnings, then the streak panel (LiveOps) shows a claim.
	local stack =
		Rules.stack(Config, data, Rules.petBonuses(Config, inventory, data), passBonus(player))
	local rate = Rules.trainGain(Config, Rules.bestZone(Config, data), Multipliers.total(stack))
	-- An AFK Cloud pot banked when the idle kick (or a crash) cut the session joins the
	-- away payout (#888), held for the welcome-back card's claim (#1187).
	local away = Rules.offline(data, rate, now) + math.floor(Rules.afkClaim(data) * rate)
	if not welcome.join(player, data, away, now, live.view(player)) then
		data.lastSeen = now
	end
	if Config.workshop then
		workshopSync:FireClient(player, { parts = data.parts, kites = data.kites })
	end
	if Config.quests then
		Quests.refresh(data, Config.quests, player.UserId, os.time())
		questSync:FireClient(player, data.quests)
	end
	if Config.journey then -- an older save has no journey yet: node 1, no points
		journeySync:FireClient(player, data.journey or { points = 0, claimed = 0 })
	end
	if Config.event then
		eventQuestSync:FireClient(player, EventQuests.state(Config, data))
		player:SetAttribute("EventTitle", data.eventTitle) -- nil clears stale attributes
		player:SetAttribute("EventHat", data.eventHat)
		player:SetAttribute("EventKite", data.eventKite)
		player:SetAttribute("EventKites", EventKites.owned(Config, data))
	end
	live.push(player)
	social.join(player, data, returning)
	if groupReward then
		groupReward.join(player, data)
	end
	task.spawn(hubBoards.join, player) -- the friends list yields
	do -- party members already here (#1212); PartyId is "" outside a party
		local FriendParty = require(ReplicatedStorage.Simulator.FriendParty)
		local function partyOf(p: Player): any
			local ok, id = pcall(function()
				return (p :: any).PartyId
			end)
			return ok and id
		end
		local ids = {}
		for _, other in Players:GetPlayers() do
			if other ~= player then
				table.insert(ids, partyOf(other))
			end
		end
		local mates = FriendParty.partySize(partyOf(player), ids)
		if mates > 0 then
			analytics.custom(player, "PartyInServer", mates)
		end
	end
	if gifts then
		gifts.join(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	task.spawn(hubBoards.leave, player) -- reads the save before its writes yield
	local data = saves.get(player)
	if data and data.rebirths > 0 then
		board.submit(player.UserId, data.rebirths)
	end
	local trade = tradeOf[player]
	if trade then
		trades.close(trade)
		syncTrade(trade, false)
	end
	paidTrading[player] = nil
	lastFumble[player] = nil
	lastHatch[player] = nil
	incomeOf[player] = nil
	autoEgg[player] = nil
	questsDirty[player] = nil
	journeyDirty[player] = nil
	eventQuestsDirty[player] = nil
	combos[player] = nil
	pulls[player] = nil
	autoCarry[player] = nil
	for _, limiter in remoteLimiters do -- each remote()'s UserId bucket (#1756)
		limiter:forget(player.UserId)
	end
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
	require(script.Unlocks).forget(player)
	zoneOf[player] = nil
	if rings then
		rings.leave(player)
	end
	social.leave(player)
	if gifts then
		gifts.leave(player)
	end
	welcome.leave(player) -- an unclaimed welcome pay is paid before the save is released
	saves.release(player)
end)
