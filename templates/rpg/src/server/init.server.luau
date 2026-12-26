-- Rpg server: characters, combat, XP, gear, quests, parties, dungeons and Robux. Clients only
-- send intents (pick a class, spend points, use an ability, equip, take a quest, invite,
-- revive); the server picks the target, works out damage, rolls drops and grants XP.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PolicyService = game:GetService("PolicyService")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Rpg.Config)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Collectibles = require(Framework.Collectibles)
local Combat = require(ReplicatedStorage.Rpg.Combat)
local LiveOps = require(Framework.LiveOps)
local MapKit = require(Framework.MapKit)
local Dungeon = require(ReplicatedStorage.Rpg.Dungeon)
local Economy = require(Framework.Economy)
local Gear = require(ReplicatedStorage.Rpg.Gear)
local Hooks = require(ReplicatedStorage.Rpg.Hooks)
local Hud = require(ReplicatedStorage.Rpg.Hud)
local Inventory = require(Framework.Inventory)
local Leaderboards = require(Framework.Leaderboards)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Odds = require(Framework.Odds)
local Onboarding = require(Framework.Onboarding)
local Party = require(ReplicatedStorage.Rpg.Party)
local Quests = require(ReplicatedStorage.Rpg.Quests)
local RandomPolicy = require(Framework.RandomPolicy)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local RewardFx = require(Framework.RewardFx)
local Rules = require(ReplicatedStorage.Rpg.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local SessionHooks = require(Framework.SessionHooks)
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
		migrations = Rules.migrations,
	}),
})
local gearPool = Collectibles.new(Config.gear)
local inventory = Inventory.new({
	collection = gearPool,
	capacity = Config.gear.capacity,
	slots = Gear.slots(Config),
})
local rng = Random.new()
local analytics = Analytics.new()

-- XP through the levelling rules; every level the server grants is a promo milestone.
local function addXp(player: Player, data: any, amount: number)
	if Rules.addXp(Config, data, amount) > 0 then
		moments.mark("milestone", `level {data.level}`, player)
	end
end
local sync: (Player, any) -> ()
-- First minute: pick a class, defeat an enemy, then take a quest. The guarantee is half a
-- level of XP.
local onboarding = Onboarding.new({
	steps = {
		{ id = "PickClass", hint = "Pick a class to start your adventure" },
		{ id = "Kill", hint = "Defeat an enemy with an ability" },
	},
	nextGoal = "Accept a quest from a quest board",
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data then
			addXp(player, data, math.floor(Rules.xpToNext(Config, data.level) / 2))
			sync(player, data)
		end
	end,
})

local function random(): number
	return rng:NextNumber()
end
local parties = Party.state()

-- Robux: Revive and Dungeon Key grants, once per receipt (framework Receipts); pass perks
-- (Double XP, Big Backpack); the paid random item gate for key runs.
local passes = Monetization.start({
	saves = saves,
	economy = Economy.new({}),
	catalogue = Catalogue.new(Config.monetization, {}),
	actions = Rules.actions(Config),
})
local policy = RandomPolicy.new(function(player)
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end)
local function perks(player: Player): any
	return Dungeon.perks(Config, function(passId)
		return passes.owns(player, passId)
	end)
end
local bags = {} -- an Inventory per capacity
local function bag(player: Player): any
	local capacity = perks(player).capacity
	bags[capacity] = bags[capacity]
		or Inventory.new({ collection = gearPool, capacity = capacity, slots = Gear.slots(Config) })
	return bags[capacity]
end
local chests = {}
for _, dungeon in Config.dungeons do
	chests[dungeon.id] = Collectibles.new(Dungeon.chestSpec(Config, dungeon))
end
local combat: { [Player]: any } = {} -- Combat.state: mana and cooldowns, not saved

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "Remotes", ReplicatedStorage

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#342).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	return event
end)
local function event(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = name, remotes
	return remote
end
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	event(name)
end
local whiff, lastWhiff: { [Player]: number } = event("Whiff"), {}
Leaderboards.serve(remotes, {})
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
local bagSent = event("Bag") -- (inventory) to the player after every change
local openBoard = event("OpenBoard") -- (quests) to the player at the board
local invited = event("Invited") -- (host's display name) to an invited player
local goalsSent = event("Goals") -- (Rules.goals) to the player after every change
local welcome = event("Welcome") -- (rested XP banked, streak calendar) to a joining player
local toasts = event("RewardToast") -- ({ player, item, rarity }) to everyone on a rare drop

-- Adds a drop to the owner's bag; a Rare or better one is toasted server-wide (social proof).
local function loot(owner: Player, data: any, item: any)
	if bag(owner):add(data, item.id) then -- a full bag drops it
		RewardFx.toast(toasts, Config.gear.rarities, {
			player = owner.DisplayName,
			item = item.name,
			rarity = item.rarity,
		})
	end
end

-- Level, XP, points and class as attributes for the HUD; stats onto the humanoid.
function sync(player: Player, data: any)
	player:SetAttribute("Class", data.class)
	player:SetAttribute("Level", data.level)
	local _, renownXp = Rules.renown(Config, data) -- past max level: XP into the next rank
	player:SetAttribute("Xp", if data.level >= Config.xp.maxLevel then renownXp else data.xp)
	player:SetAttribute("XpToNext", Rules.xpToNext(Config, data.level))
	player:SetAttribute("Points", data.points)
	player:SetAttribute("Revives", data.revives)
	player:SetAttribute("Keys", data.keys)
	player:SetAttribute("Rested", data.rested)
	player:SetAttribute("Pity", data.pity)
	bagSent:FireClient(player, data.inventory)
	goalsSent:FireClient(player, Rules.goals(Config, data))
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and data.class ~= "" then
		local derived = Rules.derived(Config, data, Gear.bonus(inventory, data))
		humanoid.MaxHealth, humanoid.WalkSpeed = derived.maxHealth, derived.walkSpeed
		for name, value in Rules.stats(Config, data, Gear.bonus(inventory, data)) do
			player:SetAttribute(name, value) -- stat totals for the HUD
		end
		player:SetAttribute("Reduction", derived.reduction)
	end
end

-- The world from the spec (#735): the town and its quest board, NPCs, a clearing per zone,
-- dungeon gates and arenas, then the sky and light for the spec's theme.
local rbx = { Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }
rbx.UDim2, rbx.Enum = UDim2, Enum
World.build(Config, MapKit, rbx, workspace)
World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)

-- Enemies: one part each in a ring round their zone's origin; respawn after a kill.
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Enemies", workspace
local enemies: { [BasePart]: any } = {}

local function spawnEnemy(zone: any, id: string, position: Vector3)
	local enemy = Combat.spawn(Config, id)
	local body = Instance.new("Part")
	body.Name, body.Anchored, body.Size = id, true, Vector3.new(3, 3, 3)
	body.Position = position
	body:SetAttribute("Enemy", id)
	body:SetAttribute("Health", enemy.health)
	body.Parent = folder
	enemies[body] = { enemy = enemy, zone = zone, position = position }
	return body
end

for _, zone in Config.zones do
	local origin = Vector3.new(zone.origin[1], zone.origin[2], zone.origin[3])
	for i = 1, zone.spawns do
		local angle = (i / zone.spawns) * 2 * math.pi
		local id = zone.enemies[(i - 1) % #zone.enemies + 1]
		spawnEnemy(zone, id, origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 20)
	end
end

-- A run ends when its boss falls, or its owner starts another, leaves the party or the game,
-- or respawns without a Revive: the boss goes with it, so runs never stack in the arena.
local function retire(owner: Player)
	for body, entry in enemies do
		if entry.run and entry.run.owner == owner then
			enemies[body] = nil
			body:Destroy()
		end
	end
end

-- Whether `owner` still has a run going: a boss of theirs is alive.
local function running(owner: Player): boolean
	for _, entry in enemies do
		if entry.run and entry.run.owner == owner then
			return true
		end
	end
	return false
end

local function vector(origin: { number }): Vector3
	return Vector3.new(origin[1], origin[2], origin[3])
end

local function near(player: Player, position: Vector3, range: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and ((root :: BasePart).Position - position).Magnitude <= range
end

-- The arenas are walled: a player inside one goes back in front of its dungeon's gate.
local function toGate(player: Player, dungeon: any?)
	for _, each in Config.dungeons do
		local character = player.Character
		local inside = character ~= nil and near(player, vector(each.arena), World.ARENA)
		if character and inside and (dungeon == nil or dungeon == each) then
			character:PivotTo(CFrame.new(vector(each.origin) - Vector3.new(0, 0, 6)))
		end
	end
end

-- The boss chest goes to the player who started the run.
local function openChest(run: any)
	local owner, pool = run.owner, chests[run.dungeon.id]
	local guaranteed = run.paid
		and policy.restricted(owner)
		and pool.byId[run.dungeon.chest.guaranteed]
	local data = saves.get(owner)
	if not data then
		return -- left before the boss fell
	end
	for _, item in
		Dungeon.chest(run.dungeon, function()
			return Odds.roll(pool, 1, random)
		end, guaranteed or nil)
	do
		loot(owner, data, item)
	end
	sync(owner, data)
end

-- Kill XP goes to the killer's party members within party.range, split with the group
-- bonus; each sharer's kill quests move on. The drop goes to the killer.
local function kill(player: Player, data: any, body: BasePart)
	local entry = enemies[body]
	enemies[body] = nil
	body:Destroy()
	local sharers = {}
	for _, userId in Party.members(parties, player.UserId) do
		local member = Players:GetPlayerByUserId(userId)
		if member and saves.get(member) and near(member, entry.position, Config.party.range) then
			table.insert(sharers, member)
		end
	end
	local xp = Party.split(Config, entry.enemy.xp, math.max(1, #sharers))
	local chain, boost = Combat.combo(combat[player], os.clock())
	player:SetAttribute("Combo", chain)
	-- When the chain lapses, so the HUD can drop the combo without another kill.
	player:SetAttribute("ComboUntil", workspace:GetServerTimeNow() + Combat.COMBO.window)
	analytics.onboarding(player, "FirstCollect")
	onboarding.rewarded(player)
	onboarding.did(player, "Kill")
	for _, member in sharers do
		local memberData = saves.get(member)
		local own = if member == player then boost else 1 -- the combo is the killer's
		local earned = Hooks.killXp(math.floor(xp * perks(member).xp * own), os.time()) -- Emberfall
		addXp(member, memberData, earned + Rules.restedBonus(memberData, earned))
		Quests.progress(Config, memberData, "kill", entry.enemy.id)
		sync(member, memberData)
	end
	local item = Gear.drop(entry.enemy, random, function()
		return Odds.roll(gearPool, 1, random)
	end, data, Config.gear.pity)
	if item then
		loot(player, data, item)
	end
	sync(player, data)
	if entry.run then
		moments.mark("boss-kill", entry.enemy.id, player) -- the dungeon boss fell
		openChest(entry.run)
		-- The walled arena has no way out: after the chest, everyone in it goes back to the gate,
		-- except players whose own run there is still going (runs share the arena).
		local dungeon = entry.run.dungeon
		task.delay(3, function()
			for _, member in Players:GetPlayers() do
				if not running(member) then
					toGate(member, dungeon)
				end
			end
		end)
	else
		task.delay(8, spawnEnemy, entry.zone, entry.enemy.id, entry.position)
	end
end

-- The nearest living enemy within `range` of the character, in a zone it has opened.
local function target(data: any, root: BasePart, range: number): BasePart?
	local best, bestDistance = nil, range
	for body, entry in enemies do
		local distance = (body.Position - root.Position).Magnitude
		if distance <= bestDistance and Combat.zoneOpen(Config, data, entry.zone.id) then
			best, bestDistance = body, distance
		end
	end
	return best
end

local function useAbility(player: Player, data: any, id: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not combat[player] or not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	local now = os.clock()
	local ability = Combat.use(Config, data, combat[player], id, now)
	local body = ability and target(data, root :: BasePart, ability.range)
	if ability and not body and Rules.whiffs(lastWhiff[player], now) then
		lastWhiff[player] = now
		whiff:FireClient(player) -- funny fail: a swing at thin air, nothing else is lost
	end
	if not body then
		return
	end
	local power = Rules.derived(Config, data, Gear.bonus(inventory, data)).power
	if Combat.hit(enemies[body].enemy, Combat.damage(ability, power, 0)) then
		kill(player, data, body)
	else
		body:SetAttribute("Health", enemies[body].enemy.health)
	end
end

-- A client intent: rate-limited and argument-checked before `handler` runs with live save data.
local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	event(name).OnServerEvent:Connect(Remote.guard({
		checks = checks,
		limiter = RateLimit.new(6, 4),
		handler = function(player, ...)
			local data = saves.get(player)
			if data then
				handler(player, data, ...)
			end
		end,
	}))
end

remote("PickClass", { Validate.string(32) }, function(player, data, id)
	if Rules.pickClass(Config, data, id) then
		combat[player] = Combat.state(Config, data)
		onboarding.did(player, "PickClass")
		sync(player, data)
	end
end)
remote("UseAbility", { Validate.string(32) }, useAbility)
-- Live ops (#337): the daily XP streak pays on a ClaimStreak tap (StreakSync out) and
-- LiveConfig events show on the panel. XP isn't an Economy balance, so the wallet stands
-- in; its DailyResult still lands on the claim buttons.
local dailySent = event("DailyResult") -- (xp paid, streak day) to the claimer
local wallet = Hooks.wallet(Config)
local live = LiveOps.start({
	config = Hooks.liveops(Config.liveops),
	saves = saves,
	economy = {
		apply = function(self, player: Player, data: any, grant: any): (boolean, string?)
			local ok, reason = wallet.apply(self, player, data, grant)
			task.defer(function() -- once the claim has recorded the streak day
				dailySent:FireClient(
					player,
					wallet.paid,
					if data.daily then data.daily.streak else 0
				)
				sync(player, data)
			end)
			return ok, reason
		end,
	},
	multipliers = {},
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, remotes)
remote(
	"Spend",
	{ Validate.oneOf(Rules.STATS), Validate.integer(1, 300) },
	function(player, data, stat, points)
		if Rules.spend(data, stat, points) then
			sync(player, data)
		end
	end
)
remote("Equip", { Validate.string(16) }, function(player, data, uid)
	if Gear.equip(inventory, data, uid) then
		sync(player, data)
	end
end)

remote("Invite", { Validate.integer(1, 2 ^ 53) }, function(player, _, userId)
	local invitee = Players:GetPlayerByUserId(userId)
	if invitee and invitee ~= player then
		Party.invite(parties, player.UserId, userId)
		invited:FireClient(invitee, player.DisplayName)
	end
end)
remote("AcceptInvite", {}, function(player)
	Party.accept(Config, parties, player.UserId)
end)
remote("LeaveParty", {}, function(player)
	Party.leave(parties, player.UserId)
	if running(player) then
		retire(player) -- their boss leaves with them, and so do they
		toGate(player)
	end
end)

-- Quests are taken and turned in at the board; pickups and NPCs move quests on.
local board = vector(Config.board.origin)
remote("AcceptQuest", { Validate.string(32) }, function(player, data, id)
	if near(player, board, 16) then
		Quests.accept(Config, data, id)
		openBoard:FireClient(player, data.quests)
		goalsSent:FireClient(player, Rules.goals(Config, data))
	end
end)
remote("TurnIn", { Validate.string(32) }, function(player, data, id)
	if near(player, board, 16) then
		addXp(player, data, Quests.turnIn(Config, data, id) * perks(player).xp)
		sync(player, data)
		openBoard:FireClient(player, data.quests)
	end
end)

local function prompt(name: string, origin: { number }, triggered: (Player, any) -> ())
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Size = name, true, Vector3.new(2, 4, 2)
	part.Position, part.Parent = vector(origin), workspace
	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText, proximity.Parent = name, part
	proximity.Triggered:Connect(function(player)
		local data = saves.get(player)
		if data then
			triggered(player, data)
		end
	end)
end

prompt(Config.board.name, Config.board.origin, function(player, data)
	openBoard:FireClient(player, data.quests)
end)
local picked: { [Player]: { [string]: number } } = {} -- a pickup counts once per 20 s
for _, pickup in Config.pickups do
	prompt(pickup.name, pickup.origin, function(player, data)
		local last = picked[player] or {}
		if os.clock() - (last[pickup.id] or -math.huge) >= 20 then
			last[pickup.id], picked[player] = os.clock(), last
			Quests.progress(Config, data, "collect", pickup.id)
			goalsSent:FireClient(player, Rules.goals(Config, data))
		end
	end)
end
for _, npc in Config.npcs do
	prompt(npc.name, npc.origin, function(player, data)
		Quests.progress(Config, data, "deliver", npc.id)
		goalsSent:FireClient(player, Rules.goals(Config, data))
	end)
end

-- Dungeons: the entrance prompt takes a free run or a key, moves the player to the arena
-- and spawns the boss; killing it opens the chest.
for _, dungeon in Config.dungeons do
	local zone = Config.zones[1]
	for _, entry in Config.zones do
		zone = if entry.id == dungeon.zone then entry else zone
	end
	prompt(dungeon.name, dungeon.origin, function(player, data)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local ok, how = false, nil
		if root then
			ok, how = Dungeon.enter(Config, data, dungeon.id, os.time())
		end
		if ok then
			retire(player)
			local arena = vector(dungeon.arena)
			player.Character:PivotTo(CFrame.new(arena))
			local boss = spawnEnemy(zone, dungeon.boss, arena + Vector3.new(0, 0, 24))
			enemies[boss].run = { owner = player, dungeon = dungeon, paid = how == "key" }
			sync(player, data)
		end
	end)
	-- A door out of the arena at any time: it ends the player's own run there.
	local exit = vector(dungeon.arena) - Vector3.new(0, 0, 24)
	prompt(
		string.format(Hud.TEXT.leaveArena, dungeon.name),
		{ exit.X, exit.Y, exit.Z },
		function(player)
			retire(player)
			toGate(player, dungeon)
		end
	)
end
local reviving: { [Player]: boolean } = {}
remote("Revive", {}, function(player, data)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local where = player.Character and player.Character:GetPivot()
	if humanoid and humanoid.Health <= 0 and Dungeon.useRevive(data) then
		reviving[player] = true -- a revive keeps the run going
		player:LoadCharacter()
		reviving[player] = nil
		player.Character:PivotTo(where)
	end
end)

-- Each second: mana comes back and enemies hit players beside them (armour applies).
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			onboarding.tick(player)
			onboarding.publish(player)
			local data, state = saves.get(player), combat[player]
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if data and state and humanoid and root then
				local derived = Rules.derived(Config, data, Gear.bonus(inventory, data))
				Combat.regen(Config, state, derived.maxMana, 1)
				player:SetAttribute("Mana", state.mana)
				for body, entry in enemies do
					if (body.Position - root.Position).Magnitude < Config.enemyReach then
						humanoid:TakeDamage(entry.enemy.damage * (1 - derived.reduction))
					end
				end
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if data and player.Parent then
		analytics.joined(player)
		local banked = Rules.rest(Config, data, os.time()) -- offline time becomes rested XP
		if data.class ~= "" then -- returning characters; a new one picks a class first
			welcome:FireClient(player, banked, SessionHooks.calendar(Hooks.DAILY, data, os.time()))
		end
		onboarding.start(player, data.class ~= "" or data.level > 1)
		combat[player] = if data.class ~= "" then Combat.state(Config, data) else nil
		player.CharacterAdded:Connect(function(character)
			if not reviving[player] then
				retire(player) -- respawned without a Revive: the run is over
			end
			character:WaitForChild("Humanoid")
			sync(player, data)
		end)
		sync(player, data)
		live.push(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	analytics.left(player)
	onboarding.left(player)
	combat[player], picked[player], lastWhiff[player] = nil, nil, nil
	Party.leave(parties, player.UserId)
	retire(player)
	parties.invites[player.UserId] = nil
	milestones.forget(player)
	badges.forget(player)
	local data = saves.get(player)
	if data then
		data.lastSeen = os.time() -- rested XP banks from here
	end
	saves.release(player)
end)
