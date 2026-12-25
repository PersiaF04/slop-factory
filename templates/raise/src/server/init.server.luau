-- Raise server: the player's creature, care stat ticks, the item shop and passes.
-- Server authority: clients only name an item to buy (checked by Validate); the server owns
-- stats, growth, coins and time. Instant Stage-Up is granted once per receipt (Receipts).
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Raise.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local Catalogue = require(Framework.Catalogue)
local Economy = require(Framework.Economy)
local Leaderboards = require(Framework.Leaderboards)
local MapKit = require(Framework.MapKit)
local Milestones = require(Framework.Milestones)
local FriendBonus = require(Framework.FriendBonus)
local LiveOps = require(Framework.LiveOps)
local Monetization = require(Framework.Monetization)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Raise.Rules)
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
			local defaults = Rules.defaults(Config)
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#327)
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
-- First minute: care for the creature once, then grow it. The guarantee pays for more care.
local onboarding = Onboarding.new({
	steps = { { id = "Care", hint = `Give your creature a {Config.items[1].name}` } },
	nextGoal = "Raise your creature to its next form",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			local amount = Config.items[1].cost
			economy:apply(
				player,
				data,
				{ currency = Config.coins, amount = amount, reason = "Raise" }
			)
		end
	end,
})
-- Co-play: raising beside friends speeds coins and growth (social.friendBonus in the spec).
local friendSpec = Config.social and Config.social.friendBonus
local friends = FriendBonus.new({
	perFriend = if friendSpec then friendSpec.perFriend else 0,
	maxFriends = if friendSpec then friendSpec.maxFriends else 0,
	isFriends = function(a, b)
		local ok, yes = pcall(a.IsFriendsWith, a, b.UserId)
		return ok and yes
	end,
})
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, Config.currencies),
	actions = Rules.actions(Config),
})

-- The world from the spec (#733): the meadow, the pen and the care, dress-up and release
-- stations and seeded scenery under a theme sky, in place of a bare baseplate.
local rbx =
	{ Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum }
World.build(Config, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "RaiseRemotes", ReplicatedStorage

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)

-- Badges award on marked moments; boards serve on request through guarded remotes (#327).
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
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

-- Server -> client: the player's own creature (stats, form, growth).
local sync = Instance.new("RemoteEvent")
sync.Name, sync.Parent = "CreatureSync", remotes

-- The creature: a placeholder Part welded beside its owner, sized by its form.
local creatures: { [Player]: Part } = {}
-- Live ops: the daily streak (ClaimStreak in, StreakSync out) and LiveConfig events, whose
-- boosts fill the `event` multiplier source and add to the weekend event boost.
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
	local boost = Rules.event(Config, os.time())
	local bonuses: { number } = multipliers.event or {}
	for _, bonus in bonuses do
		boost += bonus
	end
	return boost
end
local lastView: { [Player]: any } = {}
local function refresh(player: Player, data: any)
	local view = Rules.view(Config, data)
	local kind = Rules.promoMoment(Rules.moments(Config, lastView[player], view), data)
	lastView[player] = view
	if kind then
		moments.mark(kind, view.form, player)
	end
	view.streak = data.daily.streak
	-- Percents for the HUD: friends in the server and the weekend event.
	view.friends = math.floor(friends.bonus(player) * 100 + 0.5)
	view.event = math.floor(eventBoost() * 100 + 0.5)
	sync:FireClient(player, view)
	local body = creatures[player]
	if body then
		local worn = Rules.worn(Config, data)
		body.Size = Vector3.one * 2 * Rules.scale(Config, data)
		body.Name = Rules.form(Config, data).name
		-- Show-off: everyone sees the worn accessory's colour and name on the creature.
		body.Color = Color3.fromHex(if worn then worn.color else Config.theme.accent)
		body.Material = if worn then Enum.Material.Neon else Enum.Material.Plastic
		local tag = body:FindFirstChild("Tag")
		local label = tag and tag:FindFirstChildOfClass("TextLabel")
		if label then -- the name tag everyone reads: accessory, form and owner
			label.Text =
				`{if worn then worn.name .. " " else ""}{body.Name} · {player.DisplayName}`
		end
	end
end

local function attach(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	if creatures[player] then
		creatures[player]:Destroy()
	end
	local body = Instance.new("Part")
	body.Shape, body.CanCollide, body.Massless = Enum.PartType.Ball, false, true
	body.Color = Color3.fromHex(Config.theme.accent)
	body.CFrame = root.CFrame * CFrame.new(3, 0, 0)
	local tag = Instance.new("BillboardGui")
	tag.Name, tag.Size, tag.StudsOffset = "Tag", UDim2.fromScale(6, 1.2), Vector3.new(0, 3, 0)
	tag.MaxDistance, tag.Parent = 80, body
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(1, 1), 1, true
	label.TextColor3, label.TextStrokeTransparency = Color3.new(1, 1, 1), 0
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.Parent, label.Parent = 14, label, tag
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, body, body
	body.Parent = character
	creatures[player] = body
	local data = saves.get(player)
	if data then
		refresh(player, data)
	end
end

local itemIds = {}
for _, item in Config.items do
	table.insert(itemIds, item.id)
end
local care = Instance.new("RemoteEvent")
care.Name, care.Parent = "Care", remotes
care.OnServerEvent:Connect(Remote.guard({
	checks = { Validate.oneOf(itemIds) },
	limiter = RateLimit.new(8, 4),
	handler = function(player, id)
		local data = saves.get(player)
		if data and Rules.care(Config, economy, player, data, id) then
			onboarding.did(player, "Care")
			refresh(player, data)
		end
	end,
}))

-- Release takes no arguments: the server checks the creature has evolved.
local release = Instance.new("RemoteEvent")
release.Name, release.Parent = "Release", remotes
release.OnServerEvent:Connect(Remote.guard({
	checks = {},
	limiter = RateLimit.new(2, 1),
	handler = function(player)
		local data = saves.get(player)
		if data and Rules.release(Config, data) then
			analytics.custom(player, "Released", #data.sanctuary)
			refresh(player, data)
		end
	end,
}))

local accessoryIds = {}
for _, accessory in Config.accessories do
	table.insert(accessoryIds, accessory.id)
end
local dress = Instance.new("RemoteEvent")
dress.Name, dress.Parent = "Dress", remotes
dress.OnServerEvent:Connect(Remote.guard({
	checks = { Validate.oneOf(accessoryIds) },
	limiter = RateLimit.new(4, 2),
	handler = function(player, id)
		local data = saves.get(player)
		if data and Rules.dress(Config, economy, player, data, id) then
			refresh(player, data)
		end
	end,
}))

local function tick(player: Player, data: any, offline: boolean)
	local level, speed = Rules.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
	local boost = friends.bonus(player) + eventBoost()
	local coins, evolved = Rules.tick(Config, data, os.time(), offline, level, speed, boost)
	if coins > 0 then
		economy:apply(player, data, { currency = Config.coins, amount = coins, reason = "Raise" })
		analytics.onboarding(player, "FirstCollect")
		onboarding.rewarded(player)
	end
	onboarding.tick(player)
	onboarding.publish(player)
	if evolved then
		analytics.custom(player, "Evolved", 1)
	end
	refresh(player, data)
end

-- Every few seconds each creature's stats tick, it grows and earns.
task.spawn(function()
	while true do
		task.wait(3)
		for _, player in Players:GetPlayers() do
			local data = saves.get(player)
			if data then
				tick(player, data, false)
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if not data or not player.Parent then
		return
	end
	analytics.joined(player)
	task.spawn(friends.join, player, Players:GetPlayers()) -- friend lookups yield
	local raised = data.growth > 0 or next(data.cared) ~= nil
	onboarding.start(player, raised or economy:balance(data, Config.coins) > 0)
	tick(player, data, true) -- the capped decay while they were away
	live.push(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, currency in Config.currencies do
		local value = Instance.new("IntValue")
		value.Name, value.Value, value.Parent = currency, economy:balance(data, currency), stats
	end
	stats.Parent = player
	player.CharacterAdded:Connect(function(character)
		attach(player, character)
	end)
	if player.Character then
		attach(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	lastView[player] = nil
	analytics.left(player)
	onboarding.left(player)
	friends.leave(player)
	milestones.forget(player)
	badges.forget(player)
	if creatures[player] then
		creatures[player]:Destroy()
		creatures[player] = nil
	end
	saves.release(player)
end)
