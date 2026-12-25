-- Rng server: rolls with server RNG and the luck the odds board shows, pity, Auto Roll and
-- the Luck Potion product, and the equipped wisp around the avatar. A client only asks to roll; the server paces and picks.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Rng.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local Economy = require(Framework.Economy)
local Leaderboards = require(Framework.Leaderboards)
local MapKit = require(Framework.MapKit)
local LiveOps = require(Framework.LiveOps)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Odds = require(Framework.Odds)
local Onboarding = require(Framework.Onboarding)
local RandomPolicy = require(Framework.RandomPolicy)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Rng.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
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
			defaults.badges = {} -- Badges.award records earned ids here (#327)
			return defaults
		end)(),
	}),
})
local analytics = Analytics.new()
local pools = {
	all = Collectibles.new(Config.collection),
	pity = Collectibles.new(Rules.pitySpec(Config)),
}

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#342).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
end
Leaderboards.serve(remotes, {})

-- The world from the spec (#734): spawn plaza, the roll shrine, a crystal per rarity.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.Enum, rbx.UDim2 = Enum, UDim2
World.build(Config, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)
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
	leaderboards = {},
})
local result = Instance.new("RemoteEvent")
result.Name, result.Parent = "RollResult", remotes -- (wisp id, data.index) to the roller
local rare = Instance.new("RemoteEvent")
rare.Name, rare.Parent = "RareRoll", remotes -- (display name, wisp id) to everyone else

-- A Robux Luck Potion changes roll odds, so it is a paid random item (#320): restricted
-- players (PolicyService, fails closed) can't be prompted for one, and a grant waits until
-- the PotionRestricted attribute says false (NotProcessedYet; Roblox refunds if it never does).
local policy = RandomPolicy.new(function(player)
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end)
local potion = Rules.potionProduct(Config)

-- Exactly-once potion grants through the framework's receipt handling (wall clock, so a
-- potion keeps running across servers).
local passes = Monetization.start({
	saves = saves,
	economy = Economy.new({}),
	catalogue = Catalogue.new(Config.monetization, {}),
	actions = Rules.actions(Config, os.time, function(player)
		return player:GetAttribute("PotionRestricted") == false
	end),
})

-- Live ops: the daily streak pays free potions on a ClaimStreak tap (StreakSync out) and
-- tells the claimer through the Streak and StreakGift attributes; a running LiveConfig
-- event's boost (the `event` source) raises luck by that share, still capped at luck.max.
local multipliers: { [string]: { number } } = {}
local potions = Rules.potionWallet(Config, os.time)
local live = LiveOps.start({
	config = Rules.liveops(Config.liveops, Config.returns),
	saves = saves,
	economy = {
		apply = function(self, player: Player, data: any, grant: any): (boolean, string?)
			local ok, reason = potions.apply(self, player, data, grant)
			task.defer(function() -- once the claim has recorded the streak day
				player:SetAttribute("Streak", data.daily.streak)
				player:SetAttribute("StreakGift", grant.amount)
			end)
			return ok, reason
		end,
	},
	multipliers = multipliers,
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)

local function luck(player: Player, data: any): number
	local boost = 0
	local bonuses: { number } = multipliers.event or {}
	for _, bonus in bonuses do
		boost += bonus
	end
	local base = Rules.luck(Config, data, os.time(), function(passId)
		return passes.owns(player, passId)
	end)
	return math.min(Config.luck.max, base * (1 + boost))
end

-- The equipped wisp: one glowing part per player, welded beside the head and coloured by
-- rarity.
local function wear(player: Player, data: any)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local item = data.equipped and pools.all.byId[data.equipped]
	local old = character and character:FindFirstChild("Wisp")
	if old then
		old:Destroy()
	end
	if not head or not item then
		return
	end
	local rgb = Rules.glow(Config, item.rarity)
	local wisp = Instance.new("Part")
	wisp.Name, wisp.Shape, wisp.Material = "Wisp", Enum.PartType.Ball, Enum.Material.Neon
	wisp.Size, wisp.CanCollide, wisp.Massless = Vector3.new(0.8, 0.8, 0.8), false, true
	wisp.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	wisp.CFrame = (head :: BasePart).CFrame * CFrame.new(2, 0.5, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = head, wisp, wisp
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Parent = wisp.Color, 6, wisp
	wisp:SetAttribute("Item", item.id)
	wisp.Parent = character
end

local function equip(player: Player, data: any, id: string)
	if Rules.equip(data, id) then
		player:SetAttribute("Equipped", id)
		wear(player, data)
	end
end

local rng = Random.new()
local lastRoll: { [Player]: number } = {}
local autoOn: { [Player]: boolean } = {}
local roll: (Player, any) -> ()
-- First minute: roll once, then fill the index. The guarantee is one roll the server makes.
local onboarding = Onboarding.new({
	steps = { { id = "Roll", hint = "Tap Roll to find your first wisp" } },
	nextGoal = "Fill your collection index",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			roll(player, data)
		end
	end,
})

function roll(player: Player, data: any)
	local now = os.clock()
	if not Rules.ready(Config, lastRoll[player], now) then
		return
	end
	lastRoll[player] = now
	local boost = luck(player, data) -- pass lookups may yield: finish them before rolling
	local item = Rules.roll(Config, pools, data, function(pool)
		return Odds.roll(pool, boost, function()
			return rng:NextNumber()
		end)
	end)
	if Rules.better(Config, pools.all, data, item) then
		equip(player, data, item.id)
	end
	analytics.onboarding(player, "FirstCollect") -- the first roll is the first reward
	onboarding.rewarded(player)
	player:SetAttribute("Dry", data.dry)
	result:FireClient(player, item.id, data.index)
	for _, kind in Rules.moments(Config, data, item) do
		moments.mark(kind, item.id, player)
	end
	if Rules.announces(Config, item.rarity) then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				rare:FireClient(other, player.DisplayName, item.id)
			end
		end
	end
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

remote("Roll", {}, function(player, data)
	roll(player, data)
	onboarding.did(player, "Roll")
end)
remote("Equip", { Validate.string(32) }, function(player, data, id)
	equip(player, data, id)
end)
remote("BuyPotion", {}, function(player)
	local restricted = policy.restricted(player)
	player:SetAttribute("PotionRestricted", restricted)
	if potion and not restricted then
		MarketplaceService:PromptProductPurchase(player, potion.id)
	end
end)
remote("AutoRoll", { Validate.boolean() }, function(player, _, on)
	autoOn[player] = on or nil
end)

-- Each tick: Auto Roll for pass owners who switched it on, and the live Luck attribute.
task.spawn(function()
	while true do
		task.wait(Config.roll.seconds)
		for _, player in Players:GetPlayers() do
			onboarding.tick(player)
			onboarding.publish(player)
			local data = saves.get(player)
			if data then
				data.seenAt = os.time() -- the overnight clock, fresh in case the server stops
				player:SetAttribute("Luck", luck(player, data))
				player:SetAttribute("PotionRestricted", policy.restricted(player))
				local owns = function(passId)
					return passes.owns(player, passId)
				end
				if Rules.autoRolls(Config, autoOn[player] == true, owns) then
					roll(player, data)
				end
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	-- Before the save loads, so a potion receipt retried on join can be granted (#320).
	player:SetAttribute("PotionRestricted", policy.restricted(player))
	local data = saves.load(player)
	if data and player.Parent then
		analytics.joined(player)
		onboarding.start(player, next(data.index) ~= nil)
		-- Return hook: the free rolls the wisps made overnight, before the HUD reads the save.
		local away, best = Rules.offline(Config, pools, data, os.time(), function(pool)
			return Odds.roll(pool, luck(player, data), function()
				return rng:NextNumber()
			end)
		end)
		if best and Rules.better(Config, pools.all, data, best) then
			Rules.equip(data, best.id)
		end
		player:SetAttribute("AwayRolls", away)
		player:SetAttribute("AwayBest", best and best.id)
		player:SetAttribute("Dry", data.dry)
		player:SetAttribute("Equipped", data.equipped)
		live.push(player) -- the streak panel opens itself when today's potions are ready
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head")
			wear(player, data)
		end)
		if player.Character then
			wear(player, data)
		end
		result:FireClient(player, nil, data.index)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	onboarding.left(player)
	lastRoll[player], autoOn[player] = nil, nil
	policy.forget(player)
	milestones.forget(player)
	badges.forget(player)
	saves.release(player)
end)
