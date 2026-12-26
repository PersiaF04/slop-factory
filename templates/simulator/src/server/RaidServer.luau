-- The Sovereign raid's server wiring (#981): builds the Sky-Fortress, runs Raid on a 1 s tick,
-- takes RaidTap intents from players on a shield pad and publishes RaidSync
-- ({ phase, left, shields, total }) for the HUD. Kept out of init.server.luau, which every
-- lane touches; init only calls `start` when the spec has an event raid.
local Raid = require("./Raid")
local RaidWorld = require("./RaidWorld")

local RaidServer = {}
RaidServer.PAD = 8 -- studs from a pad's centre that count as standing on it

-- The pad index under `pos`, or nil when the player stands on none.
function RaidServer.padAt(pads: { any }, pos: any): number?
	for i, pad in pads do
		local d = pad.Position - pos
		if (d.X * d.X + d.Z * d.Z) ^ 0.5 <= RaidServer.PAD and math.abs(d.Y) < 8 then
			return i
		end
	end
	return nil
end

function RaidServer.root(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ctx: Config, Rules, rbx, remotes, remote (the guarded remote helper), saves, economy,
-- gainOf (one tap's Breeze, every multiplier) and progress (quest progress).
function RaidServer.start(ctx: any)
	local Config, Rules, rbx = ctx.Config, ctx.Rules, ctx.rbx
	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local sync = Instance.new("RemoteEvent")
	sync.Name, sync.Parent = "RaidSync", ctx.remotes
	local site = Instance.new("Model")
	site.Name, site.Parent = "SkyFortressRaid", workspace
	local centre = RaidWorld.site(rbx, site, CollectionService:GetTagged("SovereignFortress")[1])
	RaidWorld.sovereign(rbx, site, centre)
	local pads, shieldModel = {}, nil
	local function each(players: { Player }, fn: (Player, any) -> ())
		for _, player in players do
			local data = ctx.saves.get(player)
			if data then
				fn(player, data)
			end
		end
	end
	local raid = Raid.new(Config, Rules, {
		players = function()
			return Players:GetPlayers()
		end,
		placeId = game.PlaceId,
		pay = function(player, currency, amount)
			each({ player }, function(_, data)
				ctx.economy:apply(
					player,
					data,
					{ currency = currency, amount = amount, reason = "Gameplay" }
				)
			end)
		end,
		income = function(player) -- the passive rate offline earnings use, per second
			local data = ctx.saves.get(player)
			return if data then ctx.gainOf(player, data) * Rules.OFFLINE.trainsPerSecond else 0
		end,
		canDive = function(player) -- the event kites lane records owned kites by id
			local data = ctx.saves.get(player)
			return data ~= nil and data.eventKites ~= nil and data.eventKites.hammer ~= nil
		end,
		spawn = function(count)
			if shieldModel then
				shieldModel:Destroy()
			end
			pads = RaidWorld.shields(rbx, site, centre, count)
			shieldModel = site:FindFirstChild("RaidShields")
		end,
		broke = function(index, helpers)
			pads[index].Dome:Destroy()
			each(helpers, function(player, data)
				ctx.progress(player, data, "shields", 1)
			end)
		end,
		ended = function(won, joined)
			if won then
				each(joined, function(player, data)
					ctx.progress(player, data, "raidWin", 1)
				end)
			end
		end,
		publish = function(player, state)
			sync:FireClient(player, state)
		end,
	})
	ctx.remote("RaidTap", { "boolean?" }, function(player, _, dive)
		local part = RaidServer.root(player)
		local index = part and RaidServer.padAt(pads, part.Position)
		if index then
			raid.tap(player, index, dive == true, os.time())
		end
	end)

	task.spawn(function()
		while true do
			raid.tick(os.time())
			task.wait(1)
		end
	end)
	return raid
end

return RaidServer
