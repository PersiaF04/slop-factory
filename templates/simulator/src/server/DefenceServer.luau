--!strict
-- Critter Defence wiring (#1611 Part 2d): mounts the shared run when the spec's
-- `minigames.defence` block exists, pushes DefenceSync each sim tick, and takes the three
-- intents — DefenceJoin, DefencePlace {uid, pad-or-{x,z}} and DefenceNextWave. The server resolves
-- the uid to the owned, equipped critter (never the client's claimed stats) and pays
-- run rewards through the economy: Breeze by wave held, a banked egg ticket at each
-- milestone, the spec's title for clearing the tuned set.
-- Shared modules live in ReplicatedStorage.Simulator in Roblox; Lune specs load source.
local Defence = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Defence)
	else require("../shared/Defence")
local DefenceMaps = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceMaps)
	else require("../shared/DefenceMaps")
local CritterPlates = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CritterPlates)
	else require("../shared/CritterPlates")
local MinigameStats = if game
	then require(game:GetService("ReplicatedStorage").Simulator.MinigameStats)
	else require("../shared/MinigameStats")
local MinigameSession = if game
	then require(game:GetService("ReplicatedStorage").Simulator.MinigameSession)
	else require("../shared/MinigameSession")
local DefenceRun = require("./DefenceRun")
local DefenceVote = require("./DefenceVote")
local DefenceDressing = require("./DefenceDressing")
local DefenceWorld = require("./DefenceWorld")

local DefenceServer = {}

-- The session attribute (#1893): set when the pad's prompt joins a player, kept while they
-- are still in a run that isn't over and stand on the island (Defence.onIsland, the same
-- test as the client's HUD gate). Clearing it brings the plaza HUD back (PlazaHide).
function DefenceServer.keepsSession(member: boolean, done: boolean, island: boolean): boolean
	return member and not done and island
end

-- The player's run ends as a quit (respawn, death, the HUD's Quit): the guided run torn
-- down, the shared run's Breeze row dropped (the client's HUD gate closes on that sync,
-- banners and the tutorial line with it), and the session mark cleared for the plaza HUD.
function DefenceServer.endRun(player: any, endSolo: (any) -> (), shared: any, session: any)
	endSolo(player)
	shared.leave(player)
	session.leave(player, "defence")
end

-- Calls fn(player) when their character dies or a new one spawns (the Respawn button
-- does both): a run never outlives the body that was playing it.
function DefenceServer.onRespawn(player: any, fn: (any) -> ())
	local function hook(character: any)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
			or character:WaitForChild("Humanoid", 5)
		if humanoid then
			humanoid.Died:Connect(function()
				fn(player)
			end)
		end
	end
	player.CharacterAdded:Connect(function(character)
		fn(player)
		hook(character)
	end)
	if player.Character then
		task.spawn(hook, player.Character)
	end
end

-- The board the run and its stands play on: DefenceRun defaults to the same map.
local BOARD = DefenceMaps.MAPS.meadow

-- The critter's tower row: species key, plate level, rarity bonus — or nil when the
-- species isn't one of the four tower critters.
function DefenceServer.critter(item: any, collection: any): (string?, number, number)
	local tower = item and Defence.TOWERS[item.id]
	if not tower then
		return nil, 0, 0
	end
	local bonus = item.power or (collection.byId[item.id] or {}).bonus or 0
	return item.id, CritterPlates.level(item), bonus
end

-- One run's deps: rewards through the economy and the save, drone bodies through `body`
-- (spawned / park). A `solo` run is the guided first run (#1611): clearing its wave 3 marks
-- the Defence tutorial finished through ctx.tutorials.
function DefenceServer.deps(ctx: any, body: any, solo: boolean?, mapId: string?): any
	return {
		tutorial = solo,
		map = mapId or BOARD.id, -- the voted board, else the one the world builds
		roll = function()
			return math.random() -- the endless modifier's roll, kept outside the replayable sim
		end,
		pay = function(player, amount)
			local data = ctx.saves.get(player)
			if data then
				ctx.economy:apply(
					player,
					data,
					{ currency = "Breeze", amount = amount, reason = "Gameplay" }
				)
			end
		end,
		ticket = function(player)
			local data = ctx.saves.get(player)
			if data then -- a banked egg ticket, spent at the egg like a banked hatch
				data.defenceTickets = (data.defenceTickets or 0) + 1
				player:SetAttribute("DefenceTickets", data.defenceTickets)
			end
		end,
		title = function(player)
			local data, title = ctx.saves.get(player), ctx.Config.minigames.defence.title
			if data and title then
				data.defenceTitle = title
				player:SetAttribute("DefenceTitle", title)
			end
		end,
		finished = function(player)
			if ctx.tutorials then
				ctx.tutorials.finish(player, "defence")
			end
		end,
		spawned = body.spawned,
		killed = body.park,
		leaked = body.park,
	}
end

-- ctx: Config, Rules, remotes, remote (the guarded remote helper), saves, economy,
-- inventory, tutorials (shared/Tutorials.new), held (trade escrow check) and analytics.
function DefenceServer.start(ctx: any)
	local Players = game:GetService("Players")
	local sync = Instance.new("RemoteEvent")
	sync.Name, sync.Parent = "DefenceSync", ctx.remotes
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local floorY = if spawn then spawn.Position.Y + spawn.Size.Y / 2 else DefenceWorld.SITE.y
	local moved = DefenceWorld.place(ctx.rbx, function(centre, size)
		return #workspace:GetPartBoundsInBox(CFrame.new(centre), size) > 0
	end, floorY)
	local world = DefenceWorld.build(ctx.rbx, ctx.parent, moved)
	DefenceDressing.dress(ctx.rbx, ctx.parent, world.arena, ctx.tree) -- the map's tree, if any
	local free = world.pool:GetChildren()
	local mouthX, mouthZ = DefenceMaps.at(BOARD, "main", 0)
	-- Each run's pooled bodies: one marches per live drone; kills and leaks park it again.
	local function bodies()
		local live, body = {}, {}
		function body.spawned(id, typeId)
			local part = table.remove(free)
			if part then
				local rgb = DefenceWorld.BODIES[typeId] or { 80, 80, 90 }
				part.Color = ctx.rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				part.CFrame = ctx.rbx.CFrame.new(DefenceWorld.world(ctx.rbx, mouthX, mouthZ, 1.5))
				live[id] = part
			end
		end
		function body.park(id: number)
			local part = live[id]
			if part then
				live[id] = nil
				part.CFrame = world.park
				table.insert(free, part)
			end
		end
		function body.march(enemies: any)
			for id, enemy in enemies do
				if live[id] then
					live[id].CFrame =
						ctx.rbx.CFrame.new(DefenceWorld.world(ctx.rbx, enemy.x, enemy.z, 1.5))
				end
			end
		end
		return body
	end
	local shared = bodies()
	-- Guided first runs, one per player in their tutorial: { api, run, body, stands }.
	local solo: { [Player]: any } = {}
	-- L5's map rotation: `played` counts the run each board last hosted, so a tied (or
	-- empty) vote rotates to the least-recent board. `vote` is the open session; the
	-- shared run recreates on its winner when the window shuts.
	local played: { [string]: number }, runs = {}, 0
	local vote: any
	local api: any, run: any
	local function nextShared(mapId: string?)
		local members = {}
		runs += 1
		if mapId then
			played[mapId] = runs
		end
		if run then -- park the finished run's bodies and stands; solo stands stay
			for player in run.breeze do
				table.insert(members, player)
			end
			for id in run.enemies do
				shared.park(id)
			end
			local soloStands = {}
			for _, mine in solo do
				for _, stand in mine.stands do
					soloStands[stand] = true
				end
			end
			for _, child in world.arena:GetChildren() do
				if child.Name:sub(1, 13) == "DefenceTower_" and not soloStands[child] then
					child:Destroy()
				end
			end
		end
		api, run = DefenceRun.new(DefenceServer.deps(ctx, shared, nil, mapId))
		for _, player in members do
			api.join(player)
		end
	end
	nextShared(DefenceMaps.ORDER[1])
	for _, player in Players:GetPlayers() do -- anyone already here (the old `players` dep)
		api.join(player)
	end
	local function runOf(player: Player): any
		return if solo[player] then solo[player].api else api
	end
	-- The run's state plus the vote feed — nil while no window is open, so the card hides.
	local function push(player: Player)
		local state = runOf(player).state()
		if not solo[player] then
			state.vote = if vote then vote.stateFor(player) else nil
		end
		sync:FireClient(player, state)
	end
	local function endSolo(player: Player)
		local mine = solo[player]
		solo[player] = nil
		if mine then
			for id in mine.run.enemies do
				mine.body.park(id)
			end
			for _, stand in mine.stands do
				stand:Destroy()
			end
		end
	end
	local function endRun(player: Player)
		DefenceServer.endRun(player, endSolo, api, MinigameSession)
	end
	for _, player in Players:GetPlayers() do
		DefenceServer.onRespawn(player, endRun)
	end
	-- The pad prompt's join, also GoMinigame's `entered` for "defence" (a Go is already a
	-- join intent; making the player press the prompt after the move takes two presses).
	local function joinRun(player: Player)
		local save = ctx.saves.get(player)
		if save then -- the sheet's fork gate reads this level client-side (#1812)
			player:SetAttribute("DefenceWarden", MinigameStats.entry(save, "defence").level)
		end
		if not solo[player] and ctx.tutorials and ctx.tutorials.enter(player, "defence") then
			local body = bodies() -- the pad's prompt, first time: a solo guided run
			local tApi, tRun = DefenceRun.new(DefenceServer.deps(ctx, body, true))
			tApi.join(player)
			solo[player] = { api = tApi, run = tRun, body = body, stands = {} }
		end
		if solo[player] then
			push(player)
			if not MinigameSession.active(player) then
				MinigameSession.enter(player, "defence")
			end
			return
		end
		local joined = 0
		for _ in run.breeze do
			joined += 1
		end
		if joined < Defence.MAX_PLAYERS or run.breeze[player] then
			api.join(player)
			push(player)
			if not MinigameSession.active(player) then
				MinigameSession.enter(player, "defence")
			end
		end
	end
	ctx.remote("DefenceJoin", {}, function(player, _)
		joinRun(player)
	end)
	-- The spot arguments: {uid, pad} (the old client) or {uid, x, z} — a board point
	-- the run snaps and validates. Bounds only; DefenceMaps.canPlace is the real check.
	ctx.remote(
		"DefencePlace",
		{ "string(0,16)", "number(-160,160)", "number(-160,160)?" },
		function(player, data, uid, a, b)
			local item = data.inventory and data.inventory[uid]
			if not item or not item.equipped or ctx.held(player, uid) then
				return -- owned, equipped and not promised to an open trade
			end
			local towerId, level, bonus = DefenceServer.critter(item, ctx.inventory.collection)
			if not towerId then
				return
			end
			-- Placing is joining (Persia, 12-29: "the place button doesnt work"): the tray
			-- opens for anyone on the board, so a player who walked on without the pad's
			-- prompt joins here instead of having the place dropped silently.
			if not solo[player] and run.breeze[player] == nil then
				joinRun(player)
			end
			local placed = if b
				then runOf(player).placeAt(player, towerId, a, b, level, bonus, uid)
				else runOf(player).place(player, towerId, a, level, bonus, uid)
			if placed then
				local tower -- place keeps its record server-side: read the snapshot back
				for _, tw in runOf(player).state().towers do
					tower = if tw.uid == uid then tw else tower
				end
				if not tower then
					return
				end
				local rgb = DefenceWorld.HUES[towerId]
				local stand = Instance.new("Part")
				stand.Name, stand.Anchored, stand.Size =
					`DefenceTower_{uid}`, true, Vector3.new(4, 6, 4)
				stand.CFrame = CFrame.new(
					DefenceWorld.world(
						ctx.rbx,
						tower.x,
						tower.z,
						(tower.h or 0) + 3 + DefenceWorld.PAD_RISE / 2
					)
				)
				stand.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				stand.Parent = world.arena
				if solo[player] then
					table.insert(solo[player].stands, stand)
				end
			end
		end
	)
	-- The HUD's Quit (playtest, 12-30): the run ends as a respawn ends it, and the player
	-- walks back onto the hub spawn.
	ctx.remote("DefenceQuit", {}, function(player, _)
		endRun(player)
		local character = player.Character
		if spawn and character then
			character:PivotTo(spawn.CFrame + Vector3.new(0, spawn.Size.Y / 2 + 3, 0))
		end
	end)
	ctx.remote("DefenceUpgrade", { "integer(1,1000000)" }, function(player, _, seq)
		runOf(player).upgrade(player, seq)
	end)
	-- The upgrade sheet (D3): the fork pick (Warden = the defence minigame's XP level), the
	-- targeting chip and sell, which takes the tower's stand off its pad.
	ctx.remote(
		"DefenceFork",
		{ "integer(1,1000000)", "string(1,12)" },
		function(player, data, seq, fork)
			runOf(player).fork(player, seq, fork, MinigameStats.entry(data, "defence").level)
		end
	)
	ctx.remote("DefenceMode", { "integer(1,1000000)" }, function(player, _, seq)
		runOf(player).mode(player, seq)
	end)
	ctx.remote("DefenceSell", { "integer(1,1000000)" }, function(player, _, seq)
		local tower = runOf(player).state().towers
		local uid
		for _, t in tower do
			uid = if t.seq == seq and t.owner == player then t.uid else uid
		end
		if runOf(player).sell(player, seq) and uid then
			local stand = world.arena:FindFirstChild(`DefenceTower_{uid}`)
			if stand then
				stand:Destroy()
			end
		end
	end)
	ctx.remote("DefenceNextWave", {}, function(player, _)
		runOf(player).nextWave(player)
	end)
	-- The run-start map vote (L5): the pick id only — the session refuses unknown
	-- boards and casts after the window.
	ctx.remote("DefenceVote", { "string(0,16)" }, function(player, _, id)
		if vote then
			vote.cast(player, id)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		DefenceServer.onRespawn(player, endRun)
		push(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		endSolo(player)
		api.leave(player)
	end)
	task.spawn(function() -- 4 Hz sim: march live bodies, then push each player their run
		while true do
			api.tick(0.25)
			shared.march(run.enemies)
			for _, mine in solo do
				mine.api.tick(0.25)
				mine.body.march(mine.run.enemies)
			end
			for _, player in Players:GetPlayers() do
				push(player)
				if solo[player] and solo[player].run.phase == "done" then
					endSolo(player) -- "done" went out once; the next DefenceJoin is the shared run
				end
				if MinigameSession.active(player) == "defence" then
					local mine = if solo[player] then solo[player].run else run
					local root = player.Character
						and player.Character:FindFirstChild("HumanoidRootPart")
					local cf, size = world.arena:GetBoundingBox()
					local island = root ~= nil
						and Defence.onIsland(cf.Position, size, root.Position)
					local member = mine.breeze[player] ~= nil
					if not DefenceServer.keepsSession(member, mine.phase == "done", island) then
						MinigameSession.leave(player, "defence")
					end
				end
			end
			if run.phase == "done" and not vote then
				vote = DefenceVote.new(DefenceMaps, os.clock) -- the lobby picks the next board
			elseif vote and vote.left() <= 0 then
				local board = vote.winner(played)
				vote = nil
				nextShared(board)
			end
			task.wait(0.25)
		end
	end)
	local go: any = api -- the run's sealed table can't take a field under strict
	go.joinRun = joinRun -- GoMinigame's `entered` for "defence" joins the run itself
	return api
end

return DefenceServer
