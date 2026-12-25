-- Obby server: builds the course from Config, owns checkpoints (in order, at plausible
-- speed), respawns at the last checkpoint, sells stage skips exactly once and applies
-- speed/jump passes. Clients only send intents.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
require(Framework.Errors).startLive() -- live error reports (docs/analytics.md)
local Config = require(ReplicatedStorage.Obby.Config)
local Kit = require(ReplicatedStorage.Obby.Kit)
local MapKit = require(ReplicatedStorage.Framework.MapKit)
local Rules = require(ReplicatedStorage.Obby.Rules)
local Accessibility = require(Framework.Accessibility)
local Analytics = require(Framework.Analytics)
local Badges = require(Framework.Badges)
local moments = require(Framework.Moments).shared -- promo capture timeline (#205)
local Catalogue = require(Framework.Catalogue)
local Leaderboards = require(Framework.Leaderboards)
local LiveEvents = require(Framework.LiveEvents)
local LiveOps = require(Framework.LiveOps)
local Economy = require(Framework.Economy)
local Milestones = require(Framework.Milestones)
local Monetization = require(Framework.Monetization)
local Movement = require(Framework.Movement)
local Onboarding = require(Framework.Onboarding)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)

local TOTAL = #Config.stages
local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({
		version = Config.saveVersion,
		defaults = (function()
			local defaults = Rules.defaults()
			defaults.settings = Accessibility.defaults()
			defaults.badges = {} -- Badges.award records earned ids here (#324)
			return defaults
		end)(),
		migrations = Rules.migrations,
	}),
})
local bestStages = DataStoreService:GetOrderedDataStore(`{Config.name}_BestStage`)
-- Best stages through the framework board: cached friend lookups for the social goal.
local stageBoard =
	Leaderboards.new(bestStages, { pageSize = 10, maxPages = 1, ttl = 60, now = os.clock })
local friendsOf: { [Player]: { [number]: string } } = {} -- up to 6 friends' ids and names
local lastReach: { [Player]: number } = {}
local lastDeath: { [Player]: number } = {}
local fastest = DataStoreService:GetOrderedDataStore(`{Config.name}_FastestLap`)
-- The current lap: when it started (server clock) and whether it is still clean (no skip).
local runs: { [Player]: { start: number, clean: boolean } } = {}

local function startRun(player: Player, clean: boolean)
	runs[player] = { start = os.clock(), clean = clean }
	player:SetAttribute("RunStart", if clean then workspace:GetServerTimeNow() else 0)
end

local function vector(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function point(t: { number }): Movement.Point
	return { X = t[1], Y = t[2], Z = t[3] }
end

local function spawnAt(player: Player, stage: number)
	local character = player.Character
	if character then
		character:PivotTo(CFrame.new(vector(Rules.origin(stage)) + Vector3.new(0, 4, 0)))
	end
end

-- The equipped trail behind the character, in its spec colour.
local function wearTrail(player: Player, data: any)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local old = root and root:FindFirstChild("ObbyTrail")
	if old then
		old:Destroy()
	end
	local spec = Rules.trail(Config, data.trail)
	if root and spec then
		local trail, a0, a1 =
			Instance.new("Trail"), Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position, a0.Parent, a1.Parent =
			Vector3.new(0, 1, 0), Vector3.new(0, -1, 0), root, root
		trail.Name, trail.Attachment0, trail.Attachment1 = "ObbyTrail", a0, a1
		trail.Color, trail.Lifetime = ColorSequence.new(Color3.fromHex(spec.color)), 0.6
		trail.Parent = root
	end
end

-- Stage counter plus the HUD's two goals (next checkpoint, longer climb) as attributes.
local function setStage(player: Player, stage: number)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Stage")
	if value then
		value.Value = stage
	end
	local data = saves.get(player)
	if data then
		local goals = Rules.goals(Config, data, Rules.weekend(LiveEvents, os.time()))
		player:SetAttribute("NextGoal", goals.next)
		player:SetAttribute("LongGoal", goals.long or "")
	end
end

-- A trail unlocked at `checkpoint` is the climb's wow: wear it at once (reach or skip).
local function unlockAt(player: Player, data: any, checkpoint: number)
	local trail = Rules.trailAt(Config, checkpoint)
	if trail and Rules.equip(Config, data, trail.id) then
		player:SetAttribute("Unlocked", trail.name)
		wearTrail(player, data)
	end
end

-- A moment at the top, then the next lap from the bottom (reached, skipped or rejoined there).
local function nextLap(player: Player, data: any)
	task.delay(5, function()
		if saves.get(player) == data and data.stage > TOTAL then
			Rules.lap(data)
			lastReach[player] = os.clock()
			setStage(player, 1)
			spawnAt(player, 1)
			startRun(player, true)
		end
	end)
end

local analytics = Analytics.new()
-- First minute: reach the first checkpoint, then the finish. A player stuck on stage 1 for
-- 30 s is lifted to checkpoint 2 once, as the guaranteed reward.
local onboarding = Onboarding.new({
	steps = { { id = "Checkpoint", hint = "Jump along the platforms to the glowing pad" } },
	nextGoal = `Reach the finish: {TOTAL} stages`,
}, {
	analytics = analytics,
	grant = function(player)
		local data = saves.get(player)
		if data and Rules.reach(data, 2, TOTAL) then
			lastReach[player] = os.clock()
			startRun(player, false)
			setStage(player, 2)
			spawnAt(player, 2)
		end
	end,
})

local function onCheckpoint(player: Player, checkpoint: number)
	local data = saves.get(player)
	if not data then
		return
	end
	local from, now = data.stage, os.clock()
	-- Walking the stage takes time: a pad reached faster than a sprint is a teleport.
	local seconds = now - (lastReach[player] or 0)
	if
		not Movement.plausible(
			point(Rules.origin(from)),
			point(Rules.origin(checkpoint)),
			seconds,
			Movement.MAX_SPEED,
			10
		)
	then
		return
	end
	local best = data.best
	if Rules.reach(data, checkpoint, TOTAL) then
		lastReach[player] = now
		if data.best > best then -- a new best goes on the board at once, not only on leave
			task.spawn(stageBoard.submit, player.UserId, data.best)
		end
		setStage(player, checkpoint)
		moments.mark("milestone", tostring(checkpoint), player)
		unlockAt(player, data, checkpoint)
		analytics.onboarding(player, "FirstCollect")
		onboarding.rewarded(player)
		onboarding.did(player, "Checkpoint")
		if checkpoint == TOTAL + 1 then
			local run = runs[player]
			if run and Rules.finish(data, now - run.start, run.clean) then
				moments.mark("finish", Rules.clock(data.bestTime), player) -- a new personal best
			end
			-- The weekend event: any lap finished on a Saturday or Sunday earns its trail once.
			if Rules.earnWeekend(data, Rules.weekend(LiveEvents, os.time())) then
				local weekend = Config.returns.weekend
				Rules.equip(Config, data, weekend.id)
				player:SetAttribute("Unlocked", weekend.name)
				wearTrail(player, data)
			end
			nextLap(player, data)
		end
	end
end

-- The course: stage platforms plus a numbered checkpoint pad at each stage start and the finish.
local course = Instance.new("Folder")
course.Name = "Course"
local primary = Color3.fromHex(Config.theme.primary)
local spinners: { BasePart } = {}
for index, parts in Rules.layout(Config) do
	-- Harder bands drift from the theme colour toward a warning orange-red.
	local tint = primary:Lerp(Color3.fromHex("#e8590c"), (Rules.band(index, TOTAL) - 1) / 6)
	for _, part in parts do
		local platform = Instance.new("Part")
		platform.Anchored, platform.Color = true, tint
		platform.Size, platform.Position = vector(part.size), vector(part.offset)
		if part.kill then -- a hazard: touching it costs a death and the run back from the checkpoint
			platform.Color, platform.Material = Color3.fromHex("#ff4d2e"), Enum.Material.Neon
			platform.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent)
				local data = player and saves.get(player)
				if data and player and os.clock() - (lastDeath[player] or 0) > 1 then
					lastDeath[player] = os.clock()
					Rules.died(data)
					local deaths = player:FindFirstChild("leaderstats")
					deaths = deaths and deaths:FindFirstChild("Deaths")
					if deaths then
						deaths.Value = data.deaths
					end
					spawnAt(player, data.stage)
				end
			end)
		end
		if part.spin then
			table.insert(spinners, platform)
		end
		platform.Parent = course
	end
end
-- Spinners sweep their platform: half a turn a second, set on the server so every client agrees.
game:GetService("RunService").Heartbeat:Connect(function(dt)
	for _, spinner in spinners do
		spinner.CFrame *= CFrame.Angles(0, math.pi * dt, 0)
	end
end)
for _, checkpoint in Rules.checkpoints(Config) do
	local pad = Instance.new("SpawnLocation")
	pad.Name, pad.Anchored, pad.Neutral = `Checkpoint{checkpoint.number}`, true, true
	pad.Size, pad.Position = Vector3.new(12, 1, 12), vector(checkpoint.position)
	pad.Color, pad.Enabled = Color3.fromHex(Config.theme.accent), checkpoint.number == 1
	pad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then
			onCheckpoint(player, checkpoint.number)
		end
	end)
	pad.Parent = course
end
-- Seeded scenery from the map kit, beside the course and out of the jump corridor.
local scenery = Kit.scenery(Config, MapKit)
local light = scenery.colours.light
for _, prop in scenery.props do
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.CanCollide = prop.prop, true, false
	part.Size, part.Position =
		Vector3.new(6, 6, 6) * prop.scale, Vector3.new(prop.x, prop.y, prop.z)
	part.Color, part.Orientation =
		Color3.fromRGB(light[1], light[2], light[3]), Vector3.new(0, prop.rotation, 0)
	part.Parent = course
end
course.Parent = workspace

-- Free skip tokens (daily streak) live in data.currencies; the HUD reads the Skips attribute.
local economy = Economy.new({ "skips" }, function(player, _, balance)
	player:SetAttribute("Skips", balance)
end)
-- Live ops: the daily streak pays skip tokens on a ClaimStreak tap (StreakSync out) and
-- LiveConfig events show on the panel. Obby has no multiplier stack, so event boosts go
-- unused (see Rules.liveops).
local live = LiveOps.start({
	config = Rules.liveops(Config.liveops, Config.returns),
	saves = saves,
	economy = economy,
	multipliers = {},
	store = DataStoreService:GetDataStore(LiveOps.STORE),
	analytics = analytics,
}, ReplicatedStorage)

local function skipped(player: Player, data: any)
	startRun(player, false) -- a skipped lap still climbs but never sets a time
	nextLap(player, data)
	setStage(player, data.stage)
	unlockAt(player, data, data.stage)
	spawnAt(player, data.stage)
end

-- Accessibility settings: SetAccessibility intents in, AccessibilitySync out (#340).
Accessibility.serve(saves, function(name)
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, ReplicatedStorage
	return event
end)

-- Spend-a-token intent: no arguments; the server checks the token and the stage.
local useSkip = Instance.new("RemoteEvent")
useSkip.Name, useSkip.Parent = "UseSkip", ReplicatedStorage
useSkip.OnServerEvent:Connect(Remote.guard({
	checks = {},
	limiter = RateLimit.new(2, 1),
	handler = function(player)
		local data = saves.get(player)
		if data and Rules.useToken(economy, player, data, TOTAL) then
			skipped(player, data)
		end
	end,
}))

-- Pure handlers from Rules; the server only moves the player to the stage a skip reached.
local actions = Rules.actions(Config)
local skipStage = actions.skipStage
actions.skipStage = function(player, data, product)
	local ok = skipStage(player, data, product)
	if ok and player then
		skipped(player, data)
	end
	return ok
end
local passes = Monetization.start({
	saves = saves,
	economy = economy,
	catalogue = Catalogue.new(Config.monetization, {}),
	actions = actions,
})

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	for _, pass in Config.monetization.passes do
		if passes.owns(player, pass.id) then
			if pass.perk.walkSpeed then -- a named multiplier, so the client's sprint stacks on it
				humanoid:SetAttribute(
					`SpeedPass{pass.id}`,
					pass.perk.walkSpeed / Movement.BASE_SPEED
				)
			end
			humanoid.UseJumpPower = true
			humanoid.JumpPower = pass.perk.jumpPower or humanoid.JumpPower
		end
	end
	humanoid.WalkSpeed =
		Movement.speed(Movement.BASE_SPEED, Movement.fromAttributes(humanoid:GetAttributes()))
	local data = saves.get(player)
	if data then
		task.defer(spawnAt, player, data.stage)
		task.defer(wearTrail, player, data)
	end
end

Players.PlayerAdded:Connect(function(player)
	local data = saves.load(player)
	if not data then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local stage = Instance.new("IntValue")
	stage.Name, stage.Value, stage.Parent = "Stage", data.stage, stats
	local deaths = Instance.new("IntValue") -- the funny-fail counter, shown on the player list
	deaths.Name, deaths.Value, deaths.Parent = "Deaths", data.deaths, stats
	stats.Parent = player
	setStage(player, data.stage)
	-- The offline reward: a night away pays one free skip.
	local overnight = Rules.offline(Config, data, os.time())
	if overnight > 0 then
		economy:apply(
			player,
			data,
			{ currency = "skips", amount = overnight, reason = "Overnight" }
		)
	end
	data.lastSeen = os.time() -- stamped now too, so a crash before leaving never pays it twice
	player:SetAttribute("Skips", data.currencies.skips)
	live.push(player)
	startRun(player, data.stage == 1)
	nextLap(player, data)
	task.spawn(function() -- the first friends page, for the social goal
		local ok, pages = pcall(Players.GetFriendsAsync, Players, player.UserId)
		local friends = {}
		for i, friend in if ok then pages:GetCurrentPage() else {} do
			if i <= 6 then
				friends[friend.Id] = friend.Username
			end
		end
		if player.Parent then
			friendsOf[player] = friends
		end
	end)
	analytics.joined(player)
	onboarding.start(player, (data.best or 1) > 1)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end)

-- Once a second: the onboarding guarantee and hints.
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			onboarding.tick(player)
			onboarding.publish(player)
		end
	end
end)

-- Global boards, refreshed every minute into ReplicatedStorage: the top 10 best stages and the
-- 10 fastest clean laps (tenths of a second, lowest first).
local function publishBoard(store: OrderedDataStore, name: string, ascending: boolean)
	local board = Instance.new("Folder")
	board.Name, board.Parent = name, ReplicatedStorage
	task.spawn(function()
		while true do
			local ok, pages = pcall(store.GetSortedAsync, store, ascending, 10)
			if ok then
				board:ClearAllChildren()
				for rank, entry in pages:GetCurrentPage() do
					local value = Instance.new("IntValue")
					local named, player =
						pcall(Players.GetNameFromUserIdAsync, Players, tonumber(entry.key))
					value.Name = `{rank}:{if named then player else entry.key}`
					value.Value, value.Parent = entry.value, board
				end
			end
			task.wait(60)
		end
	end)
end
publishBoard(bestStages, "Leaderboard", false)
-- Every minute each player's social goal: the friend just ahead of them.
task.spawn(function()
	while true do
		for player, friends in friendsOf do
			local data, ids = saves.get(player), { player.UserId }
			for id in friends do
				table.insert(ids, id)
			end
			if data then
				local goal =
					Rules.friendGoal(stageBoard.friends(ids), player.UserId, data.best, friends)
				player:SetAttribute("FriendGoal", goal)
			end
		end
		task.wait(60)
	end
end)
publishBoard(fastest, "FastestLaps", true)

-- Milestones and the client leaderboard panel (#324): spec badges award on marked
-- moments, and the stages board serves guarded pull remotes.
for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
end
Leaderboards.serve(ReplicatedStorage, { topStages = stageBoard })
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
	leaderboards = { topStages = stageBoard },
})

Players.PlayerRemoving:Connect(function(player)
	local data = saves.get(player)
	if data then
		data.lastSeen = os.time()
		stageBoard.submit(player.UserId, data.best)
		if data.bestTime > 0 then -- tenths of a second, ascending on the board
			pcall(
				fastest.SetAsync,
				fastest,
				tostring(player.UserId),
				math.round(data.bestTime * 10)
			)
		end
	end
	analytics.left(player)
	onboarding.left(player)
	milestones.forget(player)
	badges.forget(player)
	lastReach[player], lastDeath[player], runs[player], friendsOf[player] = nil, nil, nil, nil
	saves.release(player)
end)
