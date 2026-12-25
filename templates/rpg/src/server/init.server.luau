-- Rpg server: characters, combat and XP. Clients only send intents (pick a class, use an
-- ability); the server picks the target, works out damage and grants XP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Framework = ReplicatedStorage.Framework
local Config = require(ReplicatedStorage.Rpg.Config)
local Combat = require(ReplicatedStorage.Rpg.Combat)
local RateLimit = require(Framework.RateLimit)
local Remote = require(Framework.Remote)
local Rules = require(ReplicatedStorage.Rpg.Rules)
local SaveSchema = require(Framework.SaveSchema)
local Saves = require(Framework.Saves)
local Validate = require(Framework.Validate)

local saves = Saves.new({
	profileStore = require(ServerStorage.Vendor.ProfileStore),
	storeName = Config.name,
	schema = SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults() }),
})
local live: { [Player]: any } = {} -- Combat.state: mana and cooldowns, not saved

local remotes = Instance.new("Folder")
remotes.Name, remotes.Parent = "Remotes", ReplicatedStorage

-- Level, XP, points and class as attributes for the HUD; stats onto the humanoid.
local function sync(player: Player, data: any)
	player:SetAttribute("Class", data.class)
	player:SetAttribute("Level", data.level)
	player:SetAttribute("Xp", data.xp)
	player:SetAttribute("XpToNext", Rules.xpToNext(Config, data.level))
	player:SetAttribute("Points", data.points)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and data.class ~= "" then
		local derived = Rules.derived(Config, data)
		humanoid.MaxHealth, humanoid.WalkSpeed = derived.maxHealth, derived.walkSpeed
		player:SetAttribute("Reduction", derived.reduction)
	end
end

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
end

for _, zone in Config.zones do
	local origin = Vector3.new(zone.origin[1], zone.origin[2], zone.origin[3])
	for i = 1, zone.spawns do
		local angle = (i / zone.spawns) * 2 * math.pi
		local id = zone.enemies[(i - 1) % #zone.enemies + 1]
		spawnEnemy(zone, id, origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 20)
	end
end

local function kill(player: Player, data: any, body: BasePart)
	local entry = enemies[body]
	enemies[body] = nil
	body:Destroy()
	Rules.addXp(Config, data, entry.enemy.xp)
	sync(player, data)
	task.delay(8, spawnEnemy, entry.zone, entry.enemy.id, entry.position)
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
	if not live[player] or not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	local ability = Combat.use(Config, data, live[player], id, os.clock())
	local body = ability and target(data, root :: BasePart, ability.range)
	if not body then
		return
	end
	local power = Rules.derived(Config, data).power
	if Combat.hit(enemies[body].enemy, Combat.damage(ability, power, 0)) then
		kill(player, data, body)
	else
		body:SetAttribute("Health", enemies[body].enemy.health)
	end
end

-- A client intent: rate-limited and argument-checked before `handler` runs with live save data.
local function remote(name: string, checks: { any }, handler: (Player, any, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = name, remotes
	event.OnServerEvent:Connect(Remote.guard({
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
		live[player] = Combat.state(Config, data)
		sync(player, data)
	end
end)
remote("UseAbility", { Validate.string(32) }, useAbility)

local function onPlayerAdded(player: Player)
	local data = saves.load(player)
	if data and player.Parent then
		live[player] = if data.class ~= "" then Combat.state(Config, data) else nil
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			sync(player, data)
		end)
		sync(player, data)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	live[player] = nil
	saves.release(player)
end)
