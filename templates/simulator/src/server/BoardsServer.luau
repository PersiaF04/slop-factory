-- Scoring surfaces (#888, #1210, #324): the Gust Catch star field (each shared-clock
-- window hangs stars by the plaza; a touched star pays through gainOf and the window
-- totals feed topGustStars), the global rebirth board, the hub's Top Breeze / Most
-- Rebirths / Best Combo boards and the guarded LeaderboardRequest/LeaderboardSync pair.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local Catch = require("./Catch")
local World = require("./World")
local HubLeaderboards = require("./HubLeaderboards")
local MinigameStats = if game
	then require(game:GetService("ReplicatedStorage").Simulator.MinigameStats)
	else require("../shared/MinigameStats")

local BoardsServer = {}

-- ctx: Config, rules, rbx, root (world.root), remotes, players, saves, economy, gainOf
-- (eco's), rush, progress (questProgress), leaderboards (Framework.Leaderboards), mapKit
-- (Framework.MapKit), hubBoards (the HubBoards rules module), store, dataStoreService,
-- analytics. Returns { gust, top, hub }: gust feeds topGustStars, top is the rebirth
-- board the Rebirth intent and the leave hook submit to, hub is the hub leaderboards the
-- economy hook, spawn statues and JoinServer reach through init's lazy getter.
function BoardsServer.start(ctx: any)
	local Config, Rules, Leaderboards = ctx.Config, ctx.rules, ctx.leaderboards
	local Players = ctx.players

	-- Gust Catch (#888): the window totals feed the topGustStars leaderboard — the server
	-- owns counts, payout and the board.
	local gustBoard
	if Rules.minigames(Config).gust then
		local catchSync = Instance.new("RemoteEvent")
		catchSync.Name, catchSync.Parent = "CatchSync", ctx.remotes
		local games = ctx.root:FindFirstChild("Minigames")
		if not games then
			games = Instance.new("Model")
			games.Name, games.Parent = "Minigames", ctx.root
		end
		local field = Instance.new("Folder")
		field.Name, field.Parent = "GustCatch", games
		gustBoard = Leaderboards.new(
			ctx.store(function()
				return ctx.dataStoreService:GetOrderedDataStore(`{Config.name}_GustStars`)
			end),
			{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
		)
		local catch -- forward-declared: the open handler below collects through it
		catch = Catch.new(Config, Rules, {
			open = function(stars)
				for _, star in World.stars(Config, ctx.mapKit, ctx.rbx, field, stars, os.time()) do
					star.Touched:Connect(function(hit)
						local player = hit
							and hit.Parent
							and Players:GetPlayerFromCharacter(hit.Parent)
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
				local data = ctx.saves.get(player)
				if data then
					local gain = ctx.gainOf(player, data) * Rules.starPay(Config)
					ctx.economy:apply(player, data, {
						currency = Config.train.currency,
						amount = gain,
						reason = "Gameplay",
					})
					ctx.rush.earned(player, gain, os.time())
					ctx.progress(player, data, "earn", gain)
				end
			end,
			finish = function(caught)
				for player, count in caught do
					local data = ctx.saves.get(player)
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
				local data = ctx.saves.get(player)
				return data
					and MinigameStats.record(data, {
						id = "gust",
						score = score,
						outcome = "done",
						spec = { stars = { 15, 30, 60 } },
					}, os.time())
			end,
			send = function(player, result)
				result.go = "gust"; -- the card's Again travels to the catch pad (GoMinigame)
				(ctx.remotes:FindFirstChild("MinigameResult") :: RemoteEvent):FireClient(
					player,
					result
				)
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

	-- Global rebirth leaderboard (show-off goal): scores are written by the server on
	-- rebirth, on leave and through Milestones when a moment marks; the client panel
	-- pulls pages through the guarded LeaderboardRequest remote (#324).
	local board = Leaderboards.new(
		ctx.store(function()
			return ctx.dataStoreService:GetOrderedDataStore(`{Config.name}_Rebirths`)
		end),
		{ pageSize = 10, maxPages = 1, ttl = 60, now = os.clock }
	)
	for _, name in { "LeaderboardRequest", "LeaderboardSync" } do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = ctx.remotes
	end
	-- Hub leaderboards (#1210): Top Breeze, Most Rebirths and Best Combo, written once a
	-- minute when they grow and on leave; the panel's Global and Friends tabs read them
	-- cached.
	local hubBoards = HubLeaderboards.new({
		logic = ctx.hubBoards,
		Leaderboards = Leaderboards,
		open = function(id)
			return ctx.store(function()
				return ctx.dataStoreService:GetOrderedDataStore(`{Config.name}_{id}`)
			end)
		end,
		existing = { topRebirths = board },
		currency = Config.train.currency,
		window = Rules.COMBO.window,
		data = ctx.saves.get,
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
		analytics = ctx.analytics,
		now = os.clock,
		wait = task.wait,
	})
	Leaderboards.serve(ctx.remotes, {
		topRebirths = board,
		topGustStars = gustBoard,
		topBreeze = hubBoards.boards.topBreeze,
		topCombo = hubBoards.boards.topCombo,
	}, hubBoards.serve)
	task.spawn(function()
		while true do
			task.wait(ctx.hubBoards.SAVE_EVERY)
			hubBoards.pass(Players:GetPlayers())
		end
	end)

	return { gust = gustBoard, top = board, hub = hubBoards }
end

return BoardsServer
