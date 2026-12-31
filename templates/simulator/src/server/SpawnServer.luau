-- Spawn wiring (#888, #974, #1017, #1168): the plaza's own pad steps aside when a hand-built
-- map tags its Spawn parts, spawn perks stand at the pads' centre, an arcade bridge walks
-- the plaza out to the map's hub, and the Swirling Sand-Portal hops to the dune event place
-- while that event runs. Moved out of init.server.luau, which sits at Luau's 200-local
-- register ceiling (#1756).
local SpawnServer = {}

-- ctx: Config, rules, rbx, root (world.root), mapped, collection (CollectionService),
-- worldKit (World), players, saves, economy, hasArcade, teleport.
-- Returns { spawnAt, spawnHome } for the boards init builds later.
function SpawnServer.start(ctx: any)
	local Config, Rules, rbx = ctx.Config, ctx.rules, ctx.rbx
	local world, mapped = ctx.root, ctx.mapped
	local CollectionService, World = ctx.collection, ctx.worldKit
	local Players, saves, economy = ctx.players, ctx.saves, ctx.economy

	local plazaSpawn = world.Plaza:FindFirstChild("Spawn")
	if mapped("Spawn") and plazaSpawn then
		plazaSpawn.Enabled = false
	end
	-- Spawn perks (#888): the 2x Breeze orb and the 2x Luck potion stand at the live spawn
	-- pad. A map may tag many Spawn pads (Kite Rush's hub has 16): the perks stand at their
	-- centre, facing like the first. On a map they join the pad's island model, so the
	-- Patchwork Sky's tilt (which moves every part of an island and restores it) carries
	-- them along.
	local spawnPad: any = mapped("Spawn") or plazaSpawn
	local spawnAt: CFrame? = spawnPad and spawnPad.CFrame
	if mapped("Spawn") then
		local sum, count = Vector3.zero, 0
		for _, item in CollectionService:GetTagged("Spawn") do
			if
				item:IsA("BasePart")
				and item:IsDescendantOf(workspace)
				and not item:IsDescendantOf(world)
			then
				sum, count = sum + item.Position, count + 1
			end
		end
		spawnAt = spawnPad.CFrame.Rotation + sum / count
	end
	local spawnHome: any = if mapped("Spawn") and spawnPad.Parent:IsA("Model")
		then spawnPad.Parent
		else world
	if Rules.spawnPerks(Config) and spawnAt then
		local perks = require("./SpawnPerks").build(Config, Rules, rbx, spawnHome, spawnAt)
		require("./SpawnPerks").wire(Config, Rules, perks, {
			rbx = rbx,
			data = saves.get,
			economy = economy,
			player = function(hit)
				return hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			end,
			now = os.time,
			taken = function(player) -- the HUD sees the new cooldown and price at once
				local data = saves.get(player)
				player:SetAttribute("SpawnOrb", Rules.orbLeft(Config, data, os.time()))
				player:SetAttribute("PotionPrice", Rules.potionPrice(Config, data))
			end,
		})
	end
	-- A bridge from the arcade plaza to the map's hub: head for the hub's spawns and stop at
	-- the first walkable ground the map has under that line (level with the plaza, not a
	-- lower rim), so it meets the hub whatever the map's shape.
	local bridgeFoot: CFrame? = nil -- the bridge's plaza end, facing the hub (the Sand-Portal's spot)
	if ctx.hasArcade and mapped("Spawn") then
		local sum, count = Vector3.zero, 0
		for _, item in CollectionService:GetTagged("Spawn") do
			if item:IsA("BasePart") and not item:IsDescendantOf(world) then
				sum, count = sum + item.Position, count + 1
			end
		end
		local plaza = world.Plaza.Floor
		local from = plaza.Position + Vector3.new(0, plaza.Size.Y / 2, 0)
		local toward = Vector3.new(sum.X / count - from.X, 0, sum.Z / count - from.Z).Unit
		local look = RaycastParams.new()
		look.FilterType, look.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { world }
		for step = World.PLAZA / 2, 800, 4 do
			local hit = workspace:Raycast(
				from + toward * step + Vector3.new(0, 60, 0),
				Vector3.new(0, -120, 0),
				look
			)
			if hit and hit.Position.Y > from.Y - 3 then
				local start, finish =
					from + toward * (World.PLAZA / 2 - 2), from + toward * (step + 6)
				bridgeFoot = CFrame.lookAt(start, start + toward)
				local bridge = Instance.new("Part")
				bridge.Name, bridge.Anchored, bridge.Material =
					"ArcadeBridge", true, Enum.Material.WoodPlanks
				bridge.Size = Vector3.new(12, 1, (finish - start).Magnitude)
				bridge.CFrame = CFrame.lookAt((start + finish) / 2, finish) * CFrame.new(0, -0.5, 0)
				bridge.Color = Color3.fromRGB(196, 150, 96)
				bridge.Parent = world
				-- (#974) rope rails and wooden posts along both edges, like the map's walkways.
				local right, len = bridge.CFrame.RightVector, bridge.Size.Z
				for side = -1, 1, 2 do
					local rail = Instance.new("Part")
					rail.Name, rail.Anchored = "RopeRail", true
					rail.Size = Vector3.new(0.35, 0.35, len)
					rail.CFrame = bridge.CFrame * CFrame.new(side * 5.4, 3.6, 0)
					rail.Color, rail.Material = Color3.fromRGB(180, 150, 110), Enum.Material.Fabric
					rail.Parent = world
				end
				for d = 4, len - 2, 12 do
					for side = -1, 1, 2 do
						local post = Instance.new("Part")
						post.Name, post.Anchored, post.Material =
							"RailPost", true, Enum.Material.Wood
						post.Size = Vector3.new(0.8, 4, 0.8)
						post.CFrame = CFrame.new(
							start + toward * d + right * (side * 5.4) + Vector3.new(0, 2, 0)
						)
						post.Color = Color3.fromRGB(122, 84, 50)
						post.Parent = world
					end
				end
				break
			end
		end
	end

	-- The Swirling Sand-Portal (#1017): beside the bridge foot while the dune event runs; it
	-- hops to the event place once publish.eventPlaceIds.dune is set (read untyped: the CI
	-- stub lacks it).
	local duneView = Rules.eventView(Config, "dune")
	local portalFloor = ctx.hasArcade and world.Plaza.Floor
	if duneView and portalFloor then
		local SandPortal = require("./SandPortal")
		-- On the plaza beside the bridge's foot, facing the hub. The floor disc stands on its
		-- side, so its thickness is Size.X and its walkable top is Size.X / 2 above its centre.
		local heading = if bridgeFoot then bridgeFoot.LookVector else -Vector3.zAxis
		local spot = SandPortal.spot(portalFloor.Position, heading, World.PLAZA / 2)
		local top = portalFloor.Position.Y + portalFloor.Size.X / 2
		local ground = Vector3.new(spot.X, top, spot.Z)
		local portalAt = CFrame.lookAt(ground, ground + Vector3.new(heading.X, 0, heading.Z))
		local portal = SandPortal.start({
			rbx = rbx,
			on = function()
				return (Rules.event(duneView, os.time(), game.PlaceId))
			end,
			placeId = Rules.eventPlaceId(Config :: any, "dune"),
			teleport = ctx.teleport,
			playerOf = function(hit)
				return hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			end,
		}, portalAt, world, Rules.DUNE_TEXT, os.clock)
		task.spawn(function()
			while true do
				task.wait(1)
				portal.refresh()
			end
		end)
	end

	return { spawnAt = spawnAt, spawnHome = spawnHome }
end

return SpawnServer
