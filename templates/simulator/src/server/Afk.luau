--!strict
-- The AFK place (#972): when spec publish.afkPlaceId names this server, init.server runs
-- Afk.start instead of the main world — a calm cloud island where Breeze trickles in at
-- the AFK rate scaled by the player's best zone and multiplier, capped per visit; a free
-- wheel spin lands every AFK_ISLAND.spinEvery seconds; the playtime chest ladder pays on
-- tap; and "Back to Kite Rush" teleports to the start place. Session state is a per-visit
-- table (Rules.afkIsland), never the save. The ~20-minute idle kick stands: AfkStay is
-- the nudge's real tap, not a keepalive. Deps are injected so specs run it under Lune.
local Afk = {}
-- AfkChips lives in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local AfkChips = if game
	then require(game:GetService("ReplicatedStorage").Simulator.AfkChips)
	else require("../shared/AfkChips")
local CloudMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CloudMeshes)
	else require("../shared/CloudMeshes")

export type Deps = {
	config: any,
	rules: any,
	mapKit: any,
	rbx: any, -- the engine types (Instance/Vector3/CFrame/UDim2/Color3/Enum)
	workspace: any,
	players: any, -- the Players service
	saves: any,
	economy: any,
	dailySpin: any,
	spinDay: () -> number,
	gain: (player: Player, data: any) -> number, -- one Train tap's worth, best zone scaled
	random: () -> number,
	remote: (name: string, schema: { any }, handler: (Player, any, ...any) -> ()) -> (),
	event: (name: string) -> any, -- a server -> client RemoteEvent under Remotes
	teleport: (placeId: number, player: Player) -> (),
	sky: () -> (),
	analytics: any?, -- framework Analytics: AfkOrbPopped and AfkLeft (#1190)
}

function Afk.start(deps: Deps): any
	local config, rules, rbx = deps.config, deps.rules, deps.rbx
	local sessions: { [Player]: any } = {}

	-- The calm island: a glacier pad over a cloud belly, rim puffs, its name overhead —
	-- the AFK Cloud's own look, scaled up from the plaza's pad.
	local palette = deps.mapKit.palette(config.theme)
	local function colour(rgb: { number }): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local function block(into: any, name: string, size: any, cf: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
		part.Color, part.TopSurface, part.BottomSurface =
			colour(rgb), rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		part.Parent = into
		return part
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local island = rbx.Instance.new("Model")
	island.Name = "AfkIsland"
	island.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local pad = block(island, "Pad", v(96, 4, 96), at(0, -2, 0), palette.light)
	pad.Material = rbx.Enum.Material.Glacier
	local gui = rbx.Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset, gui.MaxDistance =
		rbx.UDim2.fromScale(10, 3), rbx.Vector3.new(0, 5, 0), 150
	local title = rbx.Instance.new("TextLabel")
	title.Size, title.BackgroundTransparency, title.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
	title.Font, title.TextColor3, title.TextStrokeTransparency =
		rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0
	title.Text = rules.AFK.name
	title.Parent, gui.Parent = gui, pad
	local belly = block(island, "Belly", v(64, 16, 64), at(0, -14, 0), palette.light)
	belly.Shape = rbx.Enum.PartType.Ball
	local base = CloudMeshes.swap(belly, "island", 64)
	if base ~= belly then -- the Blender base's top meets the pad's underside
		base.CFrame = at(0, -4 - base.Size.Y / 2, 0)
	end
	for _, puff in { { -40, -40 }, { 40, -40 }, { -40, 40 }, { 40, 40 }, { 0, -46 }, { 0, 46 } } do
		local b = block(island, "Puff", v(10, 10, 10), at(puff[1], -1, puff[2]), palette.light)
		b.Shape = rbx.Enum.PartType.Ball
		CloudMeshes.swap(b, "small", 14)
	end
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, island
	-- The island replaces the hub world: drop the map (as the dune place does) so the place
	-- doesn't hold ~33k unused instances, 200 of them overlapping the island (#1569).
	for _, child in deps.workspace:GetChildren() do
		if child:IsA("Model") and string.find(child.Name, "Map$") then
			child:Destroy()
		end
	end
	island.Parent = deps.workspace
	deps.sky() -- the same haze and procedural clouds the main world flies under

	local afkSync = deps.event("AfkSync")

	-- Breeze Pop, the island's one small game: a neon orb bobs up on the pad each minute
	-- of a visit, a tap pockets its trains, and untapped it drifts off — the orb lives
	-- in `orbs`, server-side only, and resets the session's popIn clock either way.
	local orbs: { [Player]: { part: any, at: number } } = {}
	-- A tapped orb: pays its pocketful, despawns, restarts the clock. The prompt calls
	-- this; specs call it by hand like `tick`.
	local function onPop(player: Player)
		local data, live = deps.saves.get(player), orbs[player]
		local session = sessions[player]
		if live and data and session then
			orbs[player] = nil
			session.popIn = rules.AFK_ISLAND.popEvery
			live.part:Destroy()
			local amount = math.floor(rules.AFK_ISLAND.popTrains * deps.gain(player, data))
			deps.economy:apply(
				player,
				data,
				{ currency = config.train.currency, amount = amount, reason = "Gameplay" }
			)
			afkSync:FireClient(player, "pop", amount)
			if deps.analytics then
				deps.analytics.custom(player, "AfkOrbPopped", amount)
			end
		end
	end
	local function breezePop(player: Player, session: any)
		local drift = (deps.random() - 0.5) * 60
		local orb = block(
			island,
			"BreezePop",
			v(6, 6, 6),
			at(drift, 4, (deps.random() - 0.5) * 60),
			palette.accent
		)
		orb.Shape, orb.Material = rbx.Enum.PartType.Ball, rbx.Enum.Material.Neon
		local prompt = rbx.Instance.new("ProximityPrompt")
		prompt.ObjectText, prompt.ActionText = rules.AFK.name, rules.AFK_ISLAND_TEXT.pop
		prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 14
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
		prompt.Triggered:Connect(function(who: Player)
			if who == player then
				onPop(player)
			end
		end)
		prompt.Parent = orb
		orbs[player] = { part = orb, at = session.elapsed }
	end

	-- A visit's per-second tick: trickle pay, the clocks, the attributes the island
	-- HUD reads (elapsed for the chests, spinIn, the next claimable chest, the nudge).
	-- init.server runs it once a second; specs call it by hand.
	local function tick()
		for _, player in deps.players:GetPlayers() do
			local data, session = deps.saves.get(player), sessions[player]
			if data and session then
				data.lastSeen = os.time()
				local gain = deps.gain(player, data)
				local pay = rules.afkIslandSecond(session, gain)
				if pay > 0 then
					deps.economy:apply(player, data, {
						currency = config.train.currency,
						amount = pay,
						reason = "Afk",
					})
				end
				-- Breeze Pop: the clocked orb rises, and fades if nobody taps it.
				local orb = orbs[player]
				if session.popIn <= 0 and not orb then
					breezePop(player, session)
				elseif orb and session.elapsed - orb.at >= rules.AFK_ISLAND.popFor then
					orb.part:Destroy()
					orbs[player] = nil
					session.popIn = rules.AFK_ISLAND.popEvery
				end
				player:SetAttribute("AfkElapsed", session.elapsed)
				player:SetAttribute("AfkSpinIn", session.spinIn)
				player:SetAttribute("AfkChest", rules.afkIslandChest(session) or 0)
				player:SetAttribute("AfkStay", rules.afkIslandStay(session))
				-- The rate chip's figure (#1190): server-computed, 0 once the visit's cap is paid.
				player:SetAttribute(
					"AfkRate",
					AfkChips.perMinute(rules.AFK.rate, gain, session.paid, rules.AFK_ISLAND.cap)
				)
			end
		end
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
		-- A cloud pot banked before the hop (or cut by the idle kick) joins the away pay.
		local rate = deps.gain(player, data)
		local away = rules.offline(data, rate, os.time()) + math.floor(rules.afkClaim(data) * rate)
		data.lastSeen = os.time()
		if
			away > 0
			and deps.economy:apply(
				player,
				data,
				{ currency = config.train.currency, amount = away, reason = "Offline" }
			)
		then
			afkSync:FireClient(player, "away", away)
		end
		sessions[player] = rules.afkIsland()
	end
	deps.players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in deps.players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	deps.players.PlayerRemoving:Connect(function(player)
		if orbs[player] then
			orbs[player].part:Destroy()
		end
		orbs[player] = nil
		sessions[player] = nil
		deps.saves.release(player)
	end)

	-- The chest ladder pays on tap: trains at the player's current gain, once each.
	deps.remote("AfkChest", { "integer(1,4)" }, function(player, data, i)
		local session = sessions[player]
		local trains = session and rules.afkIslandChestTake(session, i)
		if trains then
			local amount = math.floor(trains * deps.gain(player, data))
			deps.economy:apply(
				player,
				data,
				{ currency = config.train.currency, amount = amount, reason = "Afk" }
			)
			player:SetAttribute("AfkChest", rules.afkIslandChest(session) or 0)
			afkSync:FireClient(player, "chest", i, amount)
		end
	end)

	-- The free wheel spin: the island's clock spends it, DailySpin banks and rolls it.
	deps.remote("AfkSpin", {}, function(player, data)
		local session = sessions[player]
		if session and rules.afkIslandSpinTake(session) then
			deps.dailySpin.grant(data, deps.spinDay(), 1)
			local prize =
				deps.dailySpin.spin(data, deps.spinDay(), {}, rules.SPIN.prizes, deps.random)
			if prize then
				local amount = math.floor(prize.amount * deps.gain(player, data))
				deps.economy:apply(
					player,
					data,
					{ currency = config.train.currency, amount = amount, reason = "Gameplay" }
				)
				afkSync:FireClient(player, "spin", prize.name, amount)
			end
		end
	end)

	-- Back to the start place; the nudge's tap is a real input, the kick's only reset.
	deps.remote("AfkBack", {}, function(player, _data)
		-- Home is where they came from: Dev testers go back to Dev (Rules.homePlace).
		local ok, join = pcall(function()
			return (player :: any):GetJoinData()
		end)
		local home = deps.rules.homePlace(config, ok and join and join.SourcePlaceId or nil)
		local session = sessions[player]
		if deps.analytics and session then
			deps.analytics.custom(player, "AfkLeft", session.elapsed)
		end
		if home then
			deps.teleport(home, player)
		end
	end)
	deps.remote("AfkStay", {}, function(_player, _data) end)

	return { sessions = sessions, orbs = orbs, pop = onPop, tick = tick }
end

return Afk
