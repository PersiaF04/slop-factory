--!strict
-- Critter Defence wiring (#1611 Part 2d): mounts the shared run when the spec's
-- `minigames.defence` block exists, pushes DefenceSync each sim tick, and takes the three
-- intents — DefenceJoin, DefencePlace {uid, pad} and DefenceNextWave. The server resolves
-- the uid to the owned, equipped critter (never the client's claimed stats) and pays
-- run rewards through the economy: Breeze by wave held, a banked egg ticket at each
-- milestone, the spec's title for clearing the tuned set.
-- Shared modules live in ReplicatedStorage.Simulator in Roblox; Lune specs load source.
local Defence = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Defence)
	else require("../shared/Defence")
local CritterPlates = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CritterPlates)
	else require("../shared/CritterPlates")
local DefenceRun = require("./DefenceRun")
local DefenceDressing = require("./DefenceDressing")
local DefenceWorld = require("./DefenceWorld")

local DefenceServer = {}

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

-- ctx: Config, Rules, remotes, remote (the guarded remote helper), saves, economy,
-- inventory, held (trade escrow check) and analytics.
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
	DefenceDressing.dress(ctx.rbx, ctx.parent, world.arena)
	local free, live = world.pool:GetChildren(), {}
	local function park(id: number)
		local body = live[id]
		if body then
			live[id] = nil
			body.CFrame = world.park
			table.insert(free, body)
		end
	end
	local api, run = DefenceRun.new({
		players = function()
			return Players:GetPlayers()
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
		-- A pooled body marches for each live drone; kills and leaks park it again.
		spawned = function(id, typeId)
			local body = table.remove(free)
			if body then
				local rgb = DefenceWorld.BODIES[typeId] or { 80, 80, 90 }
				body.Color = ctx.rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				body.CFrame = ctx.rbx.CFrame.new(world.mouth + ctx.rbx.Vector3.new(0, 1.5, 0))
				live[id] = body
			end
		end,
		killed = park,
		leaked = park,
	})
	ctx.remote("DefenceJoin", {}, function(player, _)
		local joined = 0
		for _ in run.breeze do
			joined += 1
		end
		if joined < Defence.MAX_PLAYERS or run.breeze[player] then
			if ctx.tutorials then -- the pad's prompt: a first entry flags the guided run
				ctx.tutorials.enter(player, "defence")
			end
			api.join(player)
			sync:FireClient(player, api.state())
		end
	end)
	ctx.remote("DefencePlace", { "string(0,16)", "integer(1,12)" }, function(player, data, uid, pad)
		local item = data.inventory and data.inventory[uid]
		if not item or not item.equipped or ctx.held(player, uid) then
			return -- owned, equipped and not promised to an open trade
		end
		local towerId, level, bonus = DefenceServer.critter(item, ctx.inventory.collection)
		if towerId and api.place(player, towerId, pad, level, bonus, uid) then
			local rgb = DefenceWorld.HUES[towerId]
			local stand = Instance.new("Part")
			stand.Name, stand.Anchored, stand.Size =
				`DefenceTower_{uid}`, true, Vector3.new(4, 6, 4)
			stand.CFrame = world.pads[pad].CFrame + Vector3.new(0, 3 + DefenceWorld.PAD_RISE / 2, 0)
			stand.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			stand.Parent = world.arena
		end
	end)
	ctx.remote("DefenceUpgrade", { "integer(1,1000000)" }, function(player, _, seq)
		api.upgrade(player, seq)
	end)
	ctx.remote("DefenceNextWave", {}, function(player, _)
		api.nextWave(player)
	end)
	Players.PlayerAdded:Connect(function(player)
		sync:FireClient(player, api.state())
	end)
	Players.PlayerRemoving:Connect(api.leave)
	task.spawn(function() -- 4 Hz sim: march live bodies, then push DefenceSync
		while true do
			api.tick(0.25)
			for id, enemy in run.enemies do
				local body = live[id]
				if body then
					local at = DefenceWorld.point(ctx.rbx, enemy.route, enemy.d)
					body.CFrame = CFrame.new(at + Vector3.new(0, 1.5, 0))
				end
			end
			for _, player in Players:GetPlayers() do
				sync:FireClient(player, api.state())
			end
			task.wait(0.25)
		end
	end)
	return api
end

return DefenceServer
