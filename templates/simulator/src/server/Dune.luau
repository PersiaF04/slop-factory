--!strict
-- The dune place (#1017): when publish.eventPlaceIds.dune names this server, init.server runs
-- Dune.start instead of the main world, as the AFK place runs Afk.start: The Endless Dune-Cloud,
-- the shared save, flat Cinnamon Spice for training in the wind-storms, the way home. `config`
-- is the dune view (Rules.eventView). Deps are injected so specs run it under Lune.
local DuneGround = require("./DuneGround")
local DuneLoot = require("./DuneLoot")
local DuneQuests = require("./DuneQuests")
local DuneWorld = require("./DuneWorld")
-- Glow lives in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local Glow = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Glow)
	else require("../shared/Glow")
local Wurm = require("./Wurm")

local Dune = {}

export type Deps = {
	config: any,
	rules: any,
	rbx: any,
	workspace: any,
	terrain: any?, -- workspace.Terrain: the desert's ground (nil in specs: no Terrain fills)
	lighting: any,
	chosen: any?, -- ReplicatedStorage.ChosenMeshes.DesertChosen when the game ships it
	meshApi: any?, -- AssetService + Content for rebuilding Rojo meshes with their real MeshSize
	players: any, -- the Players service
	saves: any,
	economy: any,
	eventKites: any, -- the EventKites module, for the owned-kites attribute
	remote: (name: string, schema: { any }, handler: (Player, any, ...any) -> ()) -> (),
	event: (name: string) -> any, -- a server -> client RemoteEvent under Remotes
	teleport: (placeId: number, player: Player) -> (),
	-- Cinema.play: a cutscene beat for these players at an anchor (#1216); nil in specs.
	cutscene: ((players: { Player }, id: string, anchor: any) -> number)?,
	clock: () -> number,
	serverNow: () -> number, -- workspace:GetServerTimeNow(): the Wurm path's shared clock
	placeId: number?,
	wurmPath: any, -- the shared WurmPath module
	income: (player: Player, data: any) -> number, -- the player's own Breeze per second
	spawn: (fn: () -> ()) -> (), -- task.spawn: income lookups may yield
	-- What the server sees of a player: root position and velocity, floor material, and the
	-- character itself (a new one is a respawn). Reads the character unless a spec injects it.
	sense: ((player: Player) -> any?)?,
	eventQuests: any, -- the EventQuests module, run on the dune view by DuneQuests
	critterEgg: any, -- the CritterEgg module and its EventEgg rules, run on the dune view
	eventEgg: any,
	inventory: any,
	random: () -> number,
	restricted: (player: Player) -> boolean, -- the paid-random-item gate
	-- Accessibility.push: fires AccessibilitySync so the dune client honors the saved
	-- settings too (sound, reduced motion, Effects: Lite) (#1164); nil in specs.
	push: ((player: Player) -> ())?,
}

function Dune.start(deps: Deps): any
	local config, rbx = deps.config, deps.rbx
	local event = config.event
	local world =
		DuneWorld.build(rbx, deps.workspace, deps.lighting, deps.terrain, deps.chosen, deps.meshApi)
	local quests = DuneQuests.start({
		config = config,
		rules = deps.rules,
		eventQuests = deps.eventQuests,
		economy = deps.economy,
		remote = deps.remote,
		event = deps.event,
		income = deps.income,
		now = os.time,
	})
	local progress = quests.progress
	local lastTrain: { [Player]: number } = {}

	-- Earned Spice: one economy grant, then the earnEvent hook (quests count earnings only).
	local function pay(player: Player, data: any, amount: number, reason: string): boolean
		local grant = { currency = event.currency, amount = amount, reason = reason }
		if amount <= 0 or not deps.economy:apply(player, data, grant) then
			return false
		end
		progress(player, data, "earnEvent", amount)
		return true
	end

	local function onPlayerAdded(player: Player)
		local data = deps.saves.load(player)
		if not data then
			return
		end
		local stats = rbx.Instance.new("Folder")
		stats.Name = "leaderstats"
		for _, currency in config.currencies do
			local value = rbx.Instance.new("IntValue")
			value.Name, value.Value = currency, deps.economy:balance(data, currency)
			value.Parent = stats
		end
		stats.Parent = player
		-- The kite client flies by these, as in the main game.
		player:SetAttribute("Upgrade", data.upgrade)
		player:SetAttribute("Rebirths", data.rebirths)
		player:SetAttribute("EventKite", data.eventKite)
		player:SetAttribute("EventKites", deps.eventKites.owned(config, data))
		player:SetAttribute("EventTitle", data.eventTitle)
		player:SetAttribute("EventHat", data.eventHat)
		quests.joined(player, data)
		if deps.push then
			deps.push(player) -- the saved settings the hub pushed on its own join
		end
		-- Away time before this visit pays like anywhere else; from now on the visit is online
		-- time (poll keeps lastSeen current), so the hub never pays it as offline Breeze.
		local rate = deps.income(player, data) / deps.rules.OFFLINE.trainsPerSecond
		local away = deps.rules.offline(data, rate, os.time())
		data.lastSeen = os.time()
		if away > 0 then
			deps.economy:apply(
				player,
				data,
				{ currency = config.train.currency, amount = away, reason = "Offline" }
			)
		end
	end
	-- Thermals and mesa chests: DuneSync tells the HUD what paid ("thermal"/"chest", amount),
	-- or when a claimed chest is back ("chestWait", "m:ss").
	local sync = deps.event("DuneSync")
	local loot = DuneLoot.new({
		config = config,
		rules = deps.rules,
		thermals = DuneWorld.THERMALS,
		radius = DuneWorld.THERMAL_RADIUS,
		pay = pay,
		progress = progress,
		notify = function(player, kind, amount)
			sync:FireClient(player, kind, amount)
		end,
	})
	-- Own Breeze income, cached: the Wurm settles inside the tick and must never wait on a pass
	-- lookup (a player leaving meanwhile would lose the pay), so rates refresh off-thread.
	local incomes: { [Player]: number }, incomeAt = {}, -math.huge
	local function refreshIncomes(now: number)
		if now - incomeAt >= 1 then
			incomeAt = now
			for _, player in deps.players:GetPlayers() do
				local data = deps.saves.get(player)
				if data then
					deps.spawn(function()
						incomes[player] = deps.income(player, data)
					end)
				end
			end
		end
	end
	local sense: (Player) -> any = deps.sense
		or function(player: Player): any
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: any
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			return root
				and humanoid
				and {
					pos = root.Position,
					velocity = root.AssemblyLinearVelocity,
					floor = humanoid.FloorMaterial,
					life = character,
				}
		end
	-- The Mega-Wurm: WurmSync pushes its state; its pay lands as Spice plus own-income Breeze.
	local wurmSync = deps.event("WurmSync")
	local wurm
	wurm = Wurm.new(config, deps.rules, {
		players = function()
			return deps.players:GetPlayers()
		end,
		pay = function(player, spice, minutes)
			local data = deps.saves.get(player)
			if data then
				pay(player, data, spice, "Gameplay")
				local breeze = math.floor((incomes[player] or 0) * 60 * minutes)
				local grant =
					{ currency = config.train.currency, amount = breeze, reason = "Event" }
				if breeze > 0 then
					deps.economy:apply(player, data, grant)
				end
				sync:FireClient(player, wurm.state(deps.serverNow()).outcome, spice)
			end
		end,
		placeId = deps.placeId,
		spawn = function() -- everyone here watches it breach its pit (#1216)
			if deps.cutscene then
				local pit = DuneWorld.REGIONS.breachPit
				deps.cutscene(
					deps.players:GetPlayers(),
					"breach",
					rbx.Vector3.new(pit[1], 0, pit[2])
				)
			end
		end,
		progress = function(player, kind, amount)
			local data = deps.saves.get(player)
			if data then
				progress(player, data, kind, amount)
			end
		end,
		publish = function(player, state)
			wurmSync:FireClient(player, state)
		end,
	})
	local reach, every = event.wurm.reach or 8, event.wurm.every
	-- A ring pass: the server's own ring centres at this instant, airborne players only.
	local function rings(player: Player, at: any, airborne: boolean, now: number)
		for i = 1, event.wurm.rings or 4 do
			local centre = deps.wurmPath.ring(math.floor(now) // every, now, i)
			local gap = deps.wurmPath.distance(at, centre)
			if gap <= reach then
				wurm.hit(player, i, airborne, gap, math.floor(now))
			end
		end
	end

	-- Tremors and the no-sand glide run. A tremor halves the walk speed it finds, then restores.
	local walk: { [Player]: any } = {}
	local glideStep = nil
	for _, q in event.quests or {} do
		glideStep = if q.kind == "sandGlide" then q.id else glideStep
	end
	local ground = DuneGround.new({
		event = event,
		-- Scales back by the same factor, and only on the humanoid it slowed: a speed change
		-- meanwhile survives, and a respawned character was never slowed.
		slow = function(player, factor)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local was = walk[player]
			if humanoid and factor then
				walk[player] = { humanoid = humanoid, factor = factor }
				humanoid.WalkSpeed *= factor
			elseif was and was.humanoid == humanoid then
				humanoid.WalkSpeed /= was.factor
				walk[player] = nil
			end
		end,
		notify = function(player, kind)
			sync:FireClient(player, kind, 0)
		end,
		progress = progress,
		best = function(_player, data)
			return ((data.eventQuests or {}).progress or {})[glideStep] or 0
		end,
	})

	-- The Desert Chosen: a prompt that opens the questline card (DuneSync "quests").
	local talk = rbx.Instance.new("ProximityPrompt")
	talk.ObjectText, talk.ActionText = deps.rules.DUNE_TEXT.npc, deps.rules.DUNE_TEXT.talk
	talk.RequiresLineOfSight, talk.MaxActivationDistance = false, 12
	talk.KeyboardKeyCode, talk.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
	talk.Triggered:Connect(function(player)
		sync:FireClient(player, "openQuests", 0)
	end)
	talk.Parent = world.npc
	-- Its marker: a big "!" and its name floating over it, readable from the spawn and beyond.
	local marker = rbx.Instance.new("BillboardGui")
	marker.Name, marker.Size = "Marker", rbx.UDim2.fromScale(8, 4)
	marker.StudsOffset, marker.MaxDistance = rbx.Vector3.new(0, 8, 0), 400
	marker.LightInfluence = 0
	local stack = rbx.Instance.new("UIListLayout")
	stack.SortOrder, stack.Parent = rbx.Enum.SortOrder.LayoutOrder, marker
	for i, line in { { deps.rules.DUNE_TEXT.npcMark, 0.6 }, { deps.rules.DUNE_TEXT.npc, 0.4 } } do
		local label = rbx.Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = rbx.UDim2.fromScale(1, line[2]), 1
		label.Text, label.TextScaled, label.Font = line[1], true, rbx.Enum.Font.FredokaOne
		label.TextColor3, label.TextStrokeTransparency = rbx.Color3.fromRGB(255, 214, 120), 0
		label.LayoutOrder, label.Parent = i, marker
	end
	marker.Parent = world.npc

	-- Mesa chests: a claim swings the lid open with a spice burst for LID s, and the claimer
	-- alone (a BillboardGui in their PlayerGui) sees "claimed, back in m:ss" until it refills.
	local LID = 4
	local lidUntil: { [number]: number } = {}
	local tags: { [Player]: { [number]: any } } = {}
	local function tag(player: Player, i: number)
		local into = player:FindFirstChildOfClass("PlayerGui")
		if not into then
			return
		end
		local gui = rbx.Instance.new("BillboardGui")
		gui.Name, gui.Adornee, gui.AlwaysOnTop, gui.ResetOnSpawn =
			"ChestTimer", world.chests[i].box, true, false
		gui.Size, gui.StudsOffset = rbx.UDim2.fromScale(8, 1.6), rbx.Vector3.new(0, 4, 0)
		gui.MaxDistance = 60
		local label = rbx.Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.TextScaled =
			rbx.UDim2.fromScale(1, 1), 1, true
		label.Font, label.TextStrokeTransparency = rbx.Enum.Font.FredokaOne, 0
		label.TextColor3 = rbx.Color3.fromRGB(200, 200, 200) -- greyed: nothing in it for now
		label.Parent, gui.Parent = gui, into
		tags[player] = tags[player] or {}
		if tags[player][i] then -- refilled and claimed again before a poll dropped it
			tags[player][i].Parent:Destroy()
		end
		tags[player][i] = label
	end
	-- Each poll: tick the claimer's timers and drop the refilled ones; shut lids that are done.
	local function chestTick(player: Player, now: number)
		local mine: { [number]: any } = tags[player] or {}
		for i, label in mine do
			local left = loot.left(player, i, now)
			if left <= 0 then
				label.Parent:Destroy()
				mine[i] = nil
			else
				label.Text = string.format(deps.rules.DUNE_TEXT.chestBack, DuneLoot.clock(left))
			end
		end
	end
	local function lidTick(now: number)
		for i, shutAt in lidUntil do
			if now >= shutAt then
				world.chests[i].lid.CFrame, lidUntil[i] = world.chests[i].shut, nil
			end
		end
	end
	local mesas = {} -- chest indexes, for MesaReady (#1143)
	for i, chest in world.chests do
		table.insert(mesas, i)
		chest.box:SetAttribute("Mesa", i)
		local prompt = rbx.Instance.new("ProximityPrompt")
		prompt.ObjectText, prompt.ActionText = deps.rules.DUNE_TEXT.mesa, deps.rules.DUNE_TEXT.open
		prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 12
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
		-- Only from beside the chest, as the server sees it.
		prompt.Triggered:Connect(function(player)
			local data, seen, at = deps.saves.get(player), sense(player), chest.box.CFrame.Position
			local near = seen and (seen.pos - at).Magnitude <= prompt.MaxActivationDistance + 4
			local now = deps.clock()
			if data and near and loot.open(player, data, i, now) then
				chest.lid.CFrame, lidUntil[i] = chest.open, now + LID
				chest.burst:Emit(40)
				tag(player, i)
				chestTick(player, now)
			end
		end)
		prompt.Parent = chest.box
	end
	-- The Dune Critter Egg (pity every 25) and the three kites, for earned Spice only, while the
	-- event runs here. A hatch lands on the notice line by name; no trades run in this place.
	local function on(): boolean
		return (deps.rules.event(config, os.time(), deps.placeId))
	end
	local egg = deps.critterEgg.new(config, deps.rules, deps.eventEgg, {
		economy = deps.economy,
		inventory = deps.inventory,
		on = on,
		random = deps.random,
		held = function()
			return false
		end,
		hatched = function(player, _data, id)
			sync:FireClient(player, "hatch", (deps.rules.pet(config, id) or {}).name or id)
		end,
		sync = function() end,
		restricted = deps.restricted,
	})
	deps.remote("HatchEventEgg", { "boolean" }, egg.hatch)
	deps.remote("BuyEventKite", { "string(1,40)" }, function(player, data, id)
		if deps.eventKites.buy(config, deps.economy, player, data, id, on()) then
			player:SetAttribute("EventKites", deps.eventKites.owned(config, data))
		end
	end)
	deps.remote("EquipEventKite", { "string(1,40)?" }, function(player, data, id)
		if deps.eventKites.equip(config, data, id) then
			player:SetAttribute("EventKite", data.eventKite)
		end
	end)

	-- One poll of every player (init.server runs it each DuneLoot.POLL s; specs by hand).
	-- Gliding, as far as the server can tell: airborne and moving at kite speed. A plain jump or
	-- fall (walking pace sideways) never rides a thermal, hits a ring or runs the no-sand glide.
	local function poll()
		local now = deps.serverNow()
		refreshIncomes(deps.clock())
		wurm.tick(math.floor(now))
		-- While the sand rumbles, plumes burst along the path the Wurm is about to surface on.
		local rumbling = wurm.state(math.floor(now)).phase == "rumble"
		for i, burrow in world.trail do
			burrow.plume.Enabled = rumbling
			if rumbling then
				local under = deps.wurmPath.segment(math.floor(now) // every, now, (i - 1) * 2)
				local y = DuneWorld.floor(under.X, under.Z) + 0.5 -- on the breach pit's bowl
				burrow.part.CFrame = rbx.CFrame.new(under.X, y, under.Z)
			end
		end
		lidTick(deps.clock())
		for _, player in deps.players:GetPlayers() do
			chestTick(player, deps.clock())
			player:SetAttribute(
				"MesaReady",
				Glow.ready(mesas, function(i) -- the client's glow
					return loot.left(player, i, deps.clock())
				end)
			)
			local data, seen = deps.saves.get(player), sense(player)
			if data then
				data.lastSeen = os.time()
			end
			if data and seen then
				local airborne = seen.floor == rbx.Enum.Material.Air
				local gliding = deps.rules.gliding(seen.velocity, airborne)
				loot.ride(player, data, seen.pos, gliding, deps.clock())
				local under = if gliding
					then "air"
					elseif airborne then "fall"
					elseif seen.floor == rbx.Enum.Material.Sand then "sand"
					else "rock"
				ground.step(player, data, seen.pos, under, wurm.live(), deps.clock(), seen.life)
				if wurm.live() then
					rings(player, seen.pos, gliding, now)
				end
			end
		end
	end

	-- Once the save is in, the Wurm as it is now (#1164): a DuneReady sent before then is
	-- dropped, and a mid-eruption join would read `0/0 HP` until the next phase change.
	local function joined(player: Player)
		onPlayerAdded(player)
		if deps.saves.get(player) then
			local now = math.floor(deps.serverNow())
			wurm.tick(now)
			wurmSync:FireClient(player, wurm.state(now))
		end
	end
	deps.players.PlayerAdded:Connect(joined)
	for _, player in deps.players:GetPlayers() do
		task.spawn(joined, player)
	end
	deps.players.PlayerRemoving:Connect(function(player)
		lastTrain[player], incomes[player] = nil, nil
		loot.forget(player)
		ground.forget(player)
		tags[player] = nil
		walk[player] = nil
		deps.saves.release(player)
	end)

	-- Training in the wind-storms: flat `earn.perTap` Spice a tap, at most one per train cooldown.
	-- Only on or over the Dune-Cloud, as the server sees the player: the whole island is the storm.
	local function inStorm(player: Player): boolean
		local seen = sense(player)
		local edge = DuneWorld.SIZE / 2 + 20
		return seen ~= nil
			and math.abs(seen.pos.X) <= edge
			and math.abs(seen.pos.Z) <= edge
			and seen.pos.Y > DuneWorld.floor(seen.pos.X, seen.pos.Z) - 20
	end
	deps.remote("DuneTrain", {}, function(player, data)
		local now = deps.clock()
		if inStorm(player) and now - (lastTrain[player] or -math.huge) >= config.train.cooldown then
			lastTrain[player] = now
			pay(player, data, (event.earn or {}).perTap or 1, "Gameplay")
		end
	end)
	-- The client asks once its listeners are up: the quest card's rows and the Wurm as it is now
	-- (HP, or already beaten), which a join-time push could reach before anyone listens.
	deps.remote("DuneReady", {}, function(player, data)
		quests.joined(player, data)
		wurmSync:FireClient(player, wurm.state(math.floor(deps.serverNow())))
	end)
	-- Back to the start place, as the AFK island's way home.
	deps.remote("DuneBack", {}, function(player, _data)
		-- Home is where they came from: Dev testers go back to Dev (Rules.homePlace).
		local ok, join = pcall(function()
			return (player :: any):GetJoinData()
		end)
		local home = deps.rules.homePlace(config, ok and join and join.SourcePlaceId or nil)
		if home then
			deps.teleport(home, player)
		end
	end)

	return {
		world = world,
		pay = pay,
		loot = loot,
		poll = poll,
		wurm = wurm,
		rings = rings,
		ground = ground,
		egg = egg,
	}
end

return Dune
