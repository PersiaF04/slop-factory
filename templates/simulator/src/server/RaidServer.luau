-- The Sovereign raid's server wiring (#981): builds the Sky-Fortress, runs Raid on a 1 s tick,
-- takes RaidTap intents from players on a shield pad, rolls gust rings and publishes RaidSync
-- ({ phase, left, shields, total, result, party, me }) for the HUD. Kept out of
-- init.server.luau, which every lane touches; init only calls `start` when the spec has a raid.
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

-- Whether a gust ring rolls this second: every GUST.every seconds while a raid is on.
function RaidServer.gusting(phase: string, now: number): boolean
	return phase == "on" and now % RaidWorld.GUST.every == 0
end

-- Whether the raid build shows now, and whether its fallback deck must yield to the tagged
-- fortress. Outside the event there is no floating raid platform; inside it the fallback is
-- only a stopgap until Patchwork's real fortress appears.
function RaidServer.presence(on: boolean, fortress: boolean, fallback: boolean): (boolean, boolean)
	return on, on and fortress and fallback
end

-- The deck watch for one player `below` studs under the fortress centre and `away` studs from it
-- across (the larger of the x and z offsets, so the square deck's corners count): whether they
-- are now marked as up on the deck, and whether to land them on the nearest island (fell,
-- airborne). Only standing on the deck arms it, so a launcher arc passing the same height
-- elsewhere is never caught; once armed it keeps watching off the footprint.
function RaidServer.watch(
	below: number,
	away: number,
	marked: boolean,
	grounded: boolean
): (boolean, boolean)
	if grounded and away <= RaidWorld.SITE.size / 2 and below < 4 and below > -20 then
		return true, false
	elseif marked and below > 60 then
		return false, not grounded -- a glide that landed on its own stays put
	end
	return marked, false
end

-- Gust rings and the fall rescue around the fortress; returns the 1 s hazard tick.
local function hazards(rbx: any, site: any, centre: any, Players: any, CollectionService: any)
	local g, marked = RaidWorld.GUST, {}
	local function gust()
		local ring = RaidWorld.gust(rbx, site, centre)
		for radius = 1, g.reach, g.grow do
			ring.Size = Vector3.new(0.4, radius * 2, radius * 2)
			for _, player in Players:GetPlayers() do
				local part = RaidServer.root(player)
				local push = part and RaidWorld.push(rbx, centre.Position, radius, part.Position)
				if part and push then
					part.AssemblyLinearVelocity = push
				end
			end
			task.wait(0.1)
		end
		ring:Destroy()
	end
	local function rescue(part: BasePart)
		local spots = {}
		for _, tag in { "ZoneSpawn", "Spawn" } do
			for _, spot in CollectionService:GetTagged(tag) do
				if spot:IsA("BasePart") then
					table.insert(spots, spot.Position)
				end
			end
		end
		if #spots > 0 then
			part.CFrame = CFrame.new(RaidWorld.nearest(spots, part.Position) + Vector3.new(0, 5, 0))
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		marked[player] = nil
	end)
	return function(phase: string, now: number)
		if RaidServer.gusting(phase, now) then
			task.spawn(gust)
		end
		for _, player in Players:GetPlayers() do
			local part = RaidServer.root(player)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if part and humanoid then
				local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
				local d = part.Position - centre.Position
				local on, fell = RaidServer.watch(
					centre.Position.Y - part.Position.Y,
					math.max(math.abs(d.X), math.abs(d.Z)),
					marked[player] == true,
					grounded
				)
				marked[player] = on or nil
				if fell then
					rescue(part)
				end
			end
		end
	end
end

-- ctx: Config, Rules, rbx, remotes, remote (the guarded remote helper), saves, economy,
-- gainOf (one tap's Breeze, every multiplier), progress (quest progress) and analytics.
function RaidServer.start(ctx: any)
	local Config, Rules, rbx = ctx.Config, ctx.Rules, ctx.rbx
	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local sync = Instance.new("RemoteEvent")
	sync.Name, sync.Parent = "RaidSync", ctx.remotes
	local site = Instance.new("Model")
	site.Name = "SkyFortressRaid"
	site.Parent = nil -- hidden in live until the event clock opens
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
		canDive = function(player) -- only while the owned Hammer is the flown event kite
			local data = ctx.saves.get(player)
			return data ~= nil
				and data.eventKite == "hammer"
				and (data.eventKites or {}).hammer == true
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
		ended = function(won, joined, dealt)
			for _, player in joined do -- the raid funnel's end, with each player's damage
				ctx.analytics.custom(
					player,
					if won then "RaidWon" else "RaidLost",
					dealt[player] or 0
				)
			end
			if won then
				each(joined, function(player, data)
					ctx.progress(player, data, "raidWin", 1)
				end)
			end
		end,
		joinedRaid = function(player)
			ctx.analytics.custom(player, "RaidJoined", 1)
		end,
		publish = function(player, state)
			sync:FireClient(player, state)
		end,
		session = ctx.session, -- MinigameSession: the plaza HUD hides for joined raiders
	})
	local practicePad = nil
	local total = math.max(1, math.floor(Config.event.raid.taps * ctx.phases.PRACTICE.hp))
	local tut = ctx.tutorials
	local joined: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	local function joinPractice(player: Player)
		local free = ctx.hub.game(player) == nil
		if free and (tut.active(player, "raid") or tut.enter(player, "raid")) then
			ctx.hub.begin(player, "raid", "tutorial")
		end
	end
	local function hitPractice(player: Player)
		joinPractice(player)
		if ctx.hub.game(player) ~= "raid" and not ctx.hub.begin(player, "raid", "play") then
			return
		end
		if ctx.hub.current(player) == "result" then -- only Again re-arms practice
			return
		end
		joined[player] = joined[player] or 0
		joined[player] += 1 -- every practice hit weighs one; Hammer weighting stays in the live raid
		tut.advance(player, "raid", "shield") -- a veteran's advance is a no-op
		if joined[player] < total then
			return
		end
		tut.advance(player, "raid", "finish") -- a veteran's advance is a no-op
		local breeze = math.floor(total * ctx.gainOf(player, ctx.saves.get(player) or {}))
		local reward = { currency = Config.train.currency, amount = breeze }
		local result = { score = joined[player], outcome = "win", rewards = { reward } }
		ctx.hub.finish(player, "raid", result)
		joined[player] = nil
		local dome = practicePad.Dome -- a broken dome fades, then reforms for the next round
		dome.Transparency = 1
		task.delay(2, function()
			dome.Transparency = 0.3
		end)
	end
	ctx.hub.register("raid", {
		stars = { 1, math.ceil(total / 2), total },
		again = function() end, -- the shield is already up for another practice round
	})
	practicePad = RaidWorld.shields(rbx, site, centre, 1)[1]
	practicePad.Parent.Name = "PracticeShield"
	local cf = centre * CFrame.new(-46, 0, -32) -- the west wall pocket, clear of the rings
	practicePad.CFrame, practicePad.Dome.CFrame = cf, cf
	ctx.remote("RaidTap", { "boolean?" }, function(player, _, dive)
		local part = RaidServer.root(player)
		local on = Rules.event(Config, os.time(), game.PlaceId)
		if on and part and RaidServer.padAt({ practicePad }, part.Position) then
			hitPractice(player)
			return
		end
		local index = part and RaidServer.padAt(pads, part.Position)
		if index and tut.done(player, "raid") then -- the first raid is practice only
			raid.tap(player, index, dive == true, os.time())
		end
	end)

	-- Raid Revive (a product): onto a shield pad on the deck, and back in the raid.
	function raid.revive(player: Player)
		local part, pad = RaidServer.root(player), pads[1]
		if part and pad and raid.rejoin(player) then
			part.CFrame = CFrame.new(pad.Position + Vector3.new(0, 5, 0))
		end
	end

	Players.PlayerAdded:Connect(function(player) -- a late joiner's HUD shows the live raid
		raid.sync(player, os.time())
	end)
	Players.PlayerRemoving:Connect(raid.forget)

	local hazard = hazards(rbx, site, centre, Players, CollectionService)
	task.spawn(function()
		while true do
			local now = os.time()
			local on = Rules.event(Config, now, game.PlaceId)
			local fortress = CollectionService:GetTagged("SovereignFortress")[1] ~= nil
			local deck = site:FindFirstChild("RaidDeck")
			local show, drop = RaidServer.presence(on, fortress, deck ~= nil)
			if drop and deck then
				deck:Destroy() -- the tagged fortress carries the deck; never z-fight or overlap it
			end
			site.Parent = if show then workspace else nil
			raid.tick(now)
			if show then
				hazard(raid.state(now).phase, now)
			end
			for _, player in Players:GetPlayers() do -- walking away pauses practice until re-entry
				local part = RaidServer.root(player)
				local d = part and part.Position - centre.Position
				local away = not show
					or not d
					or math.max(math.abs(d.X), math.abs(d.Z)) > RaidWorld.SITE.size / 2
					or math.abs(d.Y) > 20
				if not away and not tut.active(player, "raid") and not tut.done(player, "raid") then
					joinPractice(player) -- fortress entry starts the locked first run
				end
				if part and RaidServer.padAt({ practicePad }, part.Position) then
					tut.advance(player, "raid", "join") -- the plate itself moves step 1
				end
				if away and tut.active(player, "raid") then
					tut.leave(player)
					tut.publish(player)
				end
				if ctx.hub.game(player) == "raid" and away then
					ctx.hub.leave(player)
					joined[player] = nil
				end
			end
			task.wait(1)
		end
	end)
	return raid
end

return RaidServer
