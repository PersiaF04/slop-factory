-- Zone travel (#1181, #1193, #1212): the zone id list, unlocks that pay through the economy
-- and count the quest/tour progress, EnterZone's landing teleport (a hand-built map's own
-- pads come first, else the ArtWorld landing), the zone map's funnel steps and the Zone
-- Warp pass intent. Moved out of init.server.luau, which sits at Luau's 200-local-register
-- ceiling (#1756).
-- Shared rules live in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local Tour = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Tour)
	else require("../shared/Tour")

local ZonesServer = {}

-- ctx: Config, rules, remote (the guarded intent helper), remotes (the folder), economy,
-- analytics, mapped (the CollectionService tag lookup), artWorld, markers (the dressing's
-- zero-arg getter), progress (questProgress), onboarding, perkOf, zoneOf (the live
-- per-player zone table), skyZones (ZoneWorld's generated islands, with gen = ZoneGen and
-- arg, the zone id check).
-- Returns { ids, enter }.
function ZonesServer.start(ctx: any)
	local Config, Rules, remote = ctx.Config, ctx.rules, ctx.remote
	local economy, analytics, skyZones = ctx.economy, ctx.analytics, ctx.skyZones

	local zoneIds = {}
	for _, zone in Config.zones do
		table.insert(zoneIds, zone.id)
	end
	-- First zone arrivals (#1756): a server push, not an intent — the client's name card.
	local arrival = Instance.new("RemoteEvent")
	arrival.Name, arrival.Parent = "ZoneArrival", ctx.remotes

	remote("UnlockZone", { skyZones.arg }, function(player, data, zoneId)
		if Rules.unlockZone(Config, economy, player, data, zoneId) then
			skyZones.ensure(Rules.farthest(Config, data))
			ctx.progress(player, data, "unlockZone", 1)
			local first = Tour.firstZone(Config)
			if first and zoneId == first.id then -- the zone the tour names, not any paid zone
				ctx.onboarding.did(player, "Zone")
			end
		end
	end)

	local function enterZone(player: Player, data: any, zoneId: string): boolean
		local index = table.find(zoneIds, zoneId)
		local own = index
			and (if index == 1 then ctx.mapped("Spawn") else ctx.mapped("ZoneSpawn", index))
		local character = player.Character
		local landing = if own
			then own.CFrame
			else ctx.artWorld.landing(ctx.markers(), Config.zones, zoneId)
		local far = Rules.isUnlocked(Config, data, zoneId) and skyZones.landing(zoneId)
		if far then -- a generated island (#1756): stream it in before the character arrives
			landing = far
			pcall(player.RequestStreamAroundAsync, player, far.Position, 10)
		end
		if Rules.isUnlocked(Config, data, zoneId) and character and landing then
			ctx.zoneOf[player] = zoneId
			player:SetAttribute("Zone", zoneId) -- the zone map's "you are here" marker (#1181)
			character:PivotTo(landing + Vector3.new(0, 5, 0))
			if Rules.visitZone(data, zoneId) then -- first arrival: the client's name card (#1756)
				arrival:FireClient(player, zoneId)
			end
			return true
		end
		return false
	end

	remote("EnterZone", { skyZones.arg }, function(player, data, zoneId)
		enterZone(player, data, zoneId)
	end)
	-- The Journey zone map (#1181): opening it and flying from it are funnel steps. A fly is
	-- only an intent; enterZone checks the zone is unlocked, as for EnterZone.
	remote("MapOpen", {}, function(player)
		analytics.custom(player, "ZoneMapOpened", 1)
	end)
	-- The hub's zone gates (#1193): a gate's prompt or veil is a funnel step only; the
	-- UnlockZone and EnterZone it fires beside this check the save.
	remote(
		"GateUsed",
		{ "enum(unlock|travel)", skyZones.arg },
		function(player, _, how, zoneId) -- a generated island's gate too (#1756)
			local index = skyZones.gen.number(Config, zoneId)
			if how == "unlock" then
				analytics.custom(player, "ZoneGateUnlock", index)
			else
				analytics.custom(player, "ZoneGateTravel", index)
			end
		end
	)
	-- The friends chip's invite (#1212): opening the Roblox prompt and sending from it are
	-- funnel steps only; the server pays invites from join data (Invites), never from this.
	remote("InvitePrompt", { "enum(open|sent)" }, function(player, _, step)
		if step == "sent" then
			analytics.custom(player, "InviteSent", 1)
		else
			analytics.custom(player, "InvitePrompted", 1)
		end
	end)
	remote("MapFly", { skyZones.arg }, function(player, data, zoneId)
		if enterZone(player, data, zoneId) then
			analytics.custom(player, "ZoneMapFlew", skyZones.gen.number(Config, zoneId) :: number)
		end
	end)
	-- Zone Warp pass: the Warp list's intent; enterZone checks the zone is unlocked.
	remote("Warp", { skyZones.arg }, function(player, data, zoneId)
		if ctx.perkOf(player, "warp") > 0 then
			enterZone(player, data, zoneId)
		end
	end)

	return { ids = zoneIds, enter = enterZone }
end

return ZonesServer
