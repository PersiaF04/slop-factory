-- Join wiring (#1180, #1184, #1187, #1209, #1212): a player's save loads, the crashed-trade
-- recovery and analytics fire, onboarding and the tour pick up where the save left them,
-- leaderstats mirror the wallet, the welcome-back card holds the away pay, the workshop,
-- quest slates, event attributes, social, group card and friend-party funnel join, and the
-- hub boards load behind a yield. Moved out of init.server.luau, which sits at Luau's
-- 200-local-register ceiling (#1756).
-- Shared rules live in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local MinigameSession = if game
	then require(game:GetService("ReplicatedStorage").Simulator.MinigameSession)
	else require("../shared/MinigameSession")
local Tour = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Tour)
	else require("../shared/Tour")
local FriendParty = if game
	then require(game:GetService("ReplicatedStorage").Simulator.FriendParty)
	else require("../shared/FriendParty")
local EventKites = if game
	then require(game:GetService("ReplicatedStorage").Simulator.EventKites)
	else require("../shared/EventKites")

local JoinServer = {}

-- ctx: Config, rules, saves, economy, inventory, analytics, players, remote-free apis:
-- trades (recover), onboarding, accessibility, tutorials (zero-arg getter), dress
-- (showPets), inventorySync, welcome, eco (live + gainOf plumbing), workshop (sync),
-- quests, social, codes, hubBoards (zero-arg getter), gifts (zero-arg getter), zoneOf,
-- multipliersKit, products (passBonus), trio (MinigameHub's Daily Trio: sync on join).
function JoinServer.start(ctx: any)
	local Config, Rules = ctx.Config, ctx.rules
	local saves, economy, inventory, analytics =
		ctx.saves, ctx.economy, ctx.inventory, ctx.analytics
	local Players = ctx.players

	local function onPlayerAdded(player: Player)
		local data = saves.load(player)
		if not data then
			return
		end
		ctx.trades.recover(data) -- a trade a crash cut short finishes the same on both sides
		analytics.joined(player)
		local Funnel = require("./Funnel")
		Funnel.step(analytics, player, data, "FunnelJoined")
		-- The funnel's first minigame (#1756): the MinigameSession attribute marks a run's start.
		local minigames = MinigameSession
		player:GetAttributeChangedSignal(minigames.ATTR):Connect(function()
			local save = saves.get(player)
			if save and minigames.active(player) then
				Funnel.step(analytics, player, save, "FunnelMinigame")
			end
		end)
		local now = os.time()
		local returning = data.rebirths > 0
			or (data.upgrade or 0) > 0
			or (data.lastSeen or 0) > 0
			or inventory:count(data) > 0
			or economy:balance(data, Config.train.currency) > 0
		local awayGap = (data.lastSeen or 0) > 0 and (now - data.lastSeen) >= Rules.OFFLINE.min
		local tour = if returning
				and awayGap
				and type(data.tour) == "number"
				and data.tour <= #Tour.steps(Config)
			then nil
			else data.tour
		ctx.onboarding.start(player, returning, tour)
		require("./Cutscenes").publish(player, data, returning)
		ctx.tutorials().publish(player)
		player:SetAttribute(
			"RingPractice",
			Config.rings and not ctx.tutorials().done(player, "rings") or nil
		)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		for _, currency in Config.currencies do
			local value = Instance.new("IntValue")
			value.Name = currency
			value.Value = economy:balance(data, currency)
			value.Parent = stats
		end
		stats.Parent = player
		ctx.inventorySync:FireClient(player, data.inventory)
		ctx.accessibility.push(player)
		player.CharacterAdded:Connect(function(character)
			-- A respawn lands on the hub spawn, so the zone (and the map's marker, #1181)
			-- resets.
			ctx.zoneOf[player] = nil
			player:SetAttribute("Zone", nil)
			character:WaitForChild("HumanoidRootPart", 10)
			ctx.dress.showPets(player, data)
		end)
		ctx.dress.showPets(player, data)
		-- Return hooks on join: offline earnings, then the streak panel (LiveOps) shows a
		-- claim.
		local stack = Rules.stack(
			Config,
			data,
			Rules.petBonuses(Config, inventory, data),
			ctx.products.passBonus(player)
		)
		local rate =
			Rules.trainGain(Config, Rules.bestZone(Config, data), ctx.multipliersKit.total(stack))
		-- An AFK Cloud pot banked when the idle kick (or a crash) cut the session joins the
		-- away payout (#888), held for the welcome-back card's claim (#1187).
		local away = Rules.offline(data, rate, now) + math.floor(Rules.afkClaim(data) * rate)
		if not ctx.welcome.join(player, data, away, now, ctx.eco.live.view(player)) then
			data.lastSeen = now
		end
		ctx.workshop.sync(player, data)
		ctx.quests.join(player, data)
		if Config.event then
			player:SetAttribute("EventTitle", data.eventTitle) -- nil clears stale attributes
			player:SetAttribute("EventHat", data.eventHat)
			player:SetAttribute("EventKite", data.eventKite)
			player:SetAttribute("EventKites", EventKites.owned(Config, data))
		end
		ctx.eco.live.push(player)
		ctx.social.join(player, data, returning)
		ctx.codes.join(player, data) -- the group card's member reward, when a group is set
		task.spawn(ctx.hubBoards().join, player) -- the friends list yields
		do -- party members already here (#1212); PartyId is "" outside a party
			local function partyOf(p: Player): any
				local ok, id = pcall(function()
					return (p :: any).PartyId
				end)
				return ok and id
			end
			local ids = {}
			for _, other in Players:GetPlayers() do
				if other ~= player then
					table.insert(ids, partyOf(other))
				end
			end
			local mates = FriendParty.partySize(partyOf(player), ids)
			if mates > 0 then
				analytics.custom(player, "PartyInServer", mates)
			end
		end
		local gifts = ctx.gifts()
		if gifts then
			gifts.join(player)
		end
		if ctx.trio then
			ctx.trio.sync(player)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return JoinServer
