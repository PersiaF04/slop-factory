-- Tycoon server: plots, build buttons, droppers, the collector, idle income, passes and rebirth.
-- Server authority lives here: buttons and the collector are server-side touches by the
-- plot's owner. Client intents: Rebirth (no arguments) and visits (another plot, or who may visit).
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Tycoon.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Leaderboards = require(Framework.Leaderboards)
local LiveEvents = require(Framework.LiveEvents)
local LiveOps = require(Framework.LiveOps)
local MapKit = require(Framework.MapKit)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Rebirth = require(Framework.Rebirth)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Tycoon.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local SessionHooks = require(Framework.SessionHooks)
local Social = require(Framework.Social)
local Validate = require(Framework.Validate)
local Visits = require(Framework.Visits)
local Zones = require(Framework.Zones)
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

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
	return event
end)

-- Balances replicate one way, through leaderstats values the client can read.
local economy = Economy.new(Config.currencies, function(player, currency, balance)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(currency)
	if value then
		value.Value = balance
	end
end)

local analytics = Analytics.new()
-- First minute: build the first piece, bank its cash, then build the next one. The
-- guarantee pays for that next piece.
local first, second = Config.buttons[1], Config.buttons[2] or Config.buttons[1]
local onboarding = Onboarding.new({
	steps = {
		{ id = "Buy", hint = `Step on the {first.name} pad to build it` },
		{ id = "Collect", hint = "Step on the collector to bank your cash" },
	},
	nextGoal = `Build {second.name}`,
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			economy:apply(
				player,
				data,
				{ currency = Config.cash, amount = second.cost, reason = "Gameplay" }
			)
		end
	end,
})
-- Processes developer product receipts exactly once (Cash Crate) and answers pass ownership.
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
})

local plots = table.create(Config.plots, false)
-- The world from the spec (#737): ground under the plot row, a spawn plaza, a front walk
-- per plot, seeded props, and a sky and light preset per theme instead of the default sky.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.Enum = Enum
local plotXs = {}
for i = 1, Config.plots do
	plotXs[i] = Rules.plotOrigin(i)[1]
end
World.build(Config, plotXs, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)
-- Game feel (#295): one event per confirmed action tells the owner's client what to play.
local feel = Instance.new("RemoteEvent")
feel.Name, feel.Parent = "Feel", ReplicatedStorage
local lastJam: { [Player]: number } = {}
local plotOf: { [Player]: Model } = {}

local function perks(player: Player): (number, boolean)
	return Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
end

-- The spec's social block: building beside friends pays more Cash, invites pay once per save.
local social =
	Social.new({ social = Config.social, economy = economy, players = Players, data = saves.get })

-- Live ops: the daily streak pays Cash on a ClaimStreak tap (StreakSync out) and LiveConfig
-- events add their boosts to the `event` source, on top of the local weekend boost.
local multipliers: { [string]: { number } } = {}
local live = LiveOps.start({
	config = Config.liveops,
	saves = saves,
	economy = economy,
	multipliers = multipliers,
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, ReplicatedStorage)
local function eventBoost(): number
	local boost = Rules.eventBoost(Config, LiveEvents, os.time())
	local bonuses: { number } = multipliers.event or {}
	for _, bonus in bonuses do
		boost += bonus
	end
	return boost
end

local function multiplier(player: Player, data: any): number
	return Rules.multiplier(Config, data, (perks(player)), eventBoost(), social.bonus(player))
end

local function part(
	parent: Instance,
	name: string,
	size: { number },
	at: { number },
	origin: Vector3
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size = name, true, Vector3.new(size[1], size[2], size[3])
	p.Position = origin + Vector3.new(at[1], at[2], at[3])
	p.Parent = parent
	return p
end

-- Physics-free pads (#584): each pad is a Zones.box the poll loop tests at 10 Hz against the
-- owner's character position, so only the owner triggers it (a visitor just looks). `inside`
-- is the caller-owned state Zones.step diffs against.
local padZones: { [Player]: { any } } = {}
local collectorZones: { [Player]: any } = {}
local inside: { [Player]: { [any]: boolean } } = {}

local function onOwnerTouch(pad: Part, owner: Player, handler: (any) -> ())
	local zone = Zones.box(pad, pad.Size)
	zone.handler = handler
	padZones[owner] = padZones[owner] or {}
	table.insert(padZones[owner], zone)
end

-- Shows every built button's piece and every buyable button's pad; rebuilt after each change.
local function render(player: Player, data: any)
	local model = plotOf[player]
	if not model then
		return
	end
	local origin = model:GetPivot().Position
	model.Buttons:ClearAllChildren()
	-- Pads are rebuilt each render: drop the stale zones and any inside marks they held.
	padZones[player] = {}
	inside[player] = nil
	local collectorZone = collectorZones[player]
	if collectorZone then
		table.insert(padZones[player], collectorZone)
	end
	for index, button in Config.buttons do
		local _, pad, build = Rules.slot(index)
		if data.built[button.id] then
			part(model.Buttons, button.id, { 8, 6, 8 }, build, origin)
		elseif Rules.available(Config, data, button.id) then
			local p = part(model.Buttons, `Buy {button.id}`, { 6, 1, 6 }, pad, origin)
			p.CanTouch = false
			p:SetAttribute("Label", `{button.name}: {button.cost}`)
			onOwnerTouch(p, player, function(saved)
				local bought, reason = Rules.buy(Config, economy, player, saved, button.id)
				if bought then
					feel:FireClient(player, "Buy", -button.cost)
					moments.mark("milestone", button.id, player)
					onboarding.did(player, "Buy")
					render(player, saved)
				elseif reason ~= "not available" and Rules.jams(lastJam[player], os.clock()) then
					lastJam[player] = os.clock()
					feel:FireClient(player, "Jam", 0)
				end
			end)
		end
	end
end

-- Collector cash, rebirths and the next and longer goals replicate to the HUD as attributes.
local function pending(player: Player, data: any)
	player:SetAttribute("Pending", data.pending)
	player:SetAttribute("Rebirths", data.rebirths)
	local rate = Rules.perSecond(Config, data) * multiplier(player, data)
	local balance = economy:balance(data, Config.cash) + data.pending
	local cost = Rebirth.cost(Config.rebirth, data.rebirths)
	local goal, long = Rules.goals(Config, data, cost, balance, rate)
	player:SetAttribute("Goal", goal)
	player:SetAttribute("LongGoal", long)
	local id, progress, longProgress = Rules.progress(Config, data, cost, balance)
	player:SetAttribute("GoalId", id)
	player:SetAttribute("GoalProgress", progress)
	player:SetAttribute("LongProgress", longProgress)
	local now = os.time()
	local _, endsAt = Rules.eventBoost(Config, LiveEvents, now)
	local boost = eventBoost()
	local left = if endsAt then SessionHooks.countdown(endsAt, now) else nil
	local streak, event = Rules.returns(Config, data, boost, left)
	player:SetAttribute("Streak", streak)
	player:SetAttribute("Event", event)
	player:SetAttribute("Social", Rules.social(Config, social.bonus(player)))
	-- Rebirths sit beside Cash in the player list, a show-off number for the whole server.
	local shown = player:FindFirstChild("leaderstats")
	local rebirths = shown and shown:FindFirstChild("Rebirths") :: IntValue?
	if rebirths then
		rebirths.Value = data.rebirths
	end
end

local function buildPlot(player: Player, index: number, data: any)
	local origin = Rules.plotOrigin(index)
	local model = Instance.new("Model")
	model.Name = `Plot{index}`
	local floor =
		part(model, "Floor", { Rules.PLOT_SIZE, 1, Rules.PLOT_SIZE }, origin, Vector3.zero)
	model.PrimaryPart = floor
	local buttons = Instance.new("Folder")
	buttons.Name, buttons.Parent = "Buttons", model
	local collector = part(model, "Collector", { 10, 1, 10 }, { 0, 1, -40 }, floor.Position)
	collector.CanTouch = false
	-- The collector zone is created once and re-added after every pad rebuild in render().
	collectorZones[player] = Zones.box(collector, collector.Size)
	collectorZones[player].handler = function(saved)
		local collected = Rules.collect(Config, economy, player, saved)
		if collected > 0 then
			feel:FireClient(player, "Collect", collected)
			analytics.onboarding(player, "FirstCollect")
			onboarding.rewarded(player)
			onboarding.did(player, "Collect")
		end
		pending(player, saved)
	end
	model.Parent = workspace
	plotOf[player] = model
	render(player, data)
	local function spawnOnPlot(character: Model)
		character:PivotTo(floor.CFrame + Vector3.new(0, 5, 0))
	end
	player.CharacterAdded:Connect(spawnOnPlot)
	if player.Character then
		spawnOnPlot(player.Character)
	end
end

-- Every second: droppers pay into collectors, Auto Collect owners collect, lastSeen moves on.
task.spawn(function()
	local elapsed = 0
	while true do
		task.wait(1)
		elapsed += 1
		for player in plotOf do
			onboarding.tick(player)
			onboarding.publish(player)
			local data = saves.get(player)
			if data then
				local _, autoCollect = perks(player)
				Rules.tick(
					Config,
					economy,
					player,
					data,
					elapsed,
					multiplier(player, data),
					autoCollect
				)
				data.lastSeen = os.time()
				pending(player, data)
			end
		end
	end
end)

-- Pad poll at 10 Hz: each owner's character position is diffed against their zones by
-- Zones.step; an entered zone runs its handler with the owner's live save data (#584).
task.spawn(function()
	while true do
		task.wait(0.1)
		for player, zones in padZones do
			local character = player.Character :: any
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local entered = Zones.step(zones, root and { [player] = root.Position } or {}, inside)
			local data = saves.get(player)
			if data then
				for _, zone in entered[player] or {} do
					zone.handler(data)
				end
			end
		end
	end
end)

-- Global rebirth board (show-off goal): scores write on rebirth, on leave and through
-- Milestones when a moment marks; the client panel pulls pages through the guarded
-- LeaderboardRequest remote (#324).
local board = Leaderboards.new(
	DataStoreService:GetOrderedDataStore(`{Config.name}_Rebirths`),
	{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
)
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
end
Leaderboards.serve(ReplicatedStorage, { topRebirths = board })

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

local rebirth = Instance.new("RemoteEvent")
rebirth.Name = "Rebirth"
rebirth.Parent = ReplicatedStorage
rebirth.OnServerEvent:Connect(Remote.guard({
	checks = {},
	limiter = RateLimit.new(2, 1),
	handler = function(player)
		local data = saves.get(player)
		if data and Rebirth.perform(Config.rebirth, economy, player, data) then
			moments.mark("rebirth", nil, player)
			feel:FireClient(player, "Rebirth", data.rebirths)
			task.spawn(board.submit, player.UserId, data.rebirths)
			Rules.teardown(data)
			render(player, data)
			pending(player, data)
			analytics.custom(player, "Rebirth", data.rebirths)
		end
	end,
}))

-- Visits: the host's setting decides who may come and look at their plot.
local visits = Visits.new({
	settingOf = function(host)
		local data = saves.get(host)
		return if data then Rules.visitSetting(Config, data) :: any else "nobody"
	end,
	isFriends = function(a, b)
		local ok, isFriend = pcall(a.IsFriendsWith, a, b.UserId)
		return ok and isFriend
	end,
	spawnOf = function(host)
		return plotOf[host] and plotOf[host]:GetPivot().Position
	end,
})
local function intent(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, ReplicatedStorage
	event.OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(2, 1),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
			end
		end,
	}))
end
intent("Visit", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local host = Players:GetPlayerByUserId(userId)
	local spawn = host and visits.request(player, host)
	if spawn and player.Character then
		player.Character:PivotTo(CFrame.new(spawn + Vector3.new(0, 5, 0)))
	end
end)
intent("VisitSetting", { Validate.oneOf(Visits.SETTINGS) }, function(player, data, setting)
	data.visits = setting
	player:SetAttribute("Visits", setting)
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
	local built = next(data.built) ~= nil or data.rebirths > 0
	local returning = built or economy:balance(data, Config.cash) > 0
	onboarding.start(player, returning)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name, value.Value, value.Parent = currency, economy:balance(data, currency), stats
	end
	local rebirths = Instance.new("IntValue")
	rebirths.Name, rebirths.Value, rebirths.Parent = "Rebirths", data.rebirths, stats
	stats.Parent = player
	live.push(player)
	player:SetAttribute("Visits", Rules.visitSetting(Config, data))
	social.join(player, data, returning)
	local away = os.time() - (data.lastSeen or os.time())
	local idle = Rules.offline(Config, data, os.time(), multiplier(player, data))
	player:SetAttribute("Away", Rules.away(Config, idle, away))
	buildPlot(player, index, data)
	pending(player, data)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	onboarding.left(player)
	milestones.forget(player)
	badges.forget(player)
	social.leave(player)
	lastJam[player] = nil
	local data = saves.get(player)
	if data and data.rebirths > 0 then
		task.spawn(board.submit, player.UserId, data.rebirths)
	end
	padZones[player] = nil
	collectorZones[player] = nil
	inside[player] = nil
	Rules.release(plots, player)
	if plotOf[player] then
		plotOf[player]:Destroy()
		plotOf[player] = nil
	end
	saves.release(player)
end)
