-- The world build (#723, #755, #888, #972, #1168): the shared art deps (InsertService
-- loads), the spec's art-first map or the primitive plaza build, a game's EggMeshes at the
-- hatch stations, the arcade shift and gate strip beside a hand-built map, the sky dome,
-- the next-buy teaser, sky depth, the machine props and the Go-AFK pad offer.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local World = require("./World")

local WorldServer = {}

-- ctx: Config, rules, mapKit, rbx, artWorld (Framework.ArtWorld), teleport.
-- Returns { world, arcade, hasArcade, artDeps }.
function WorldServer.start(ctx: any)
	local Config, Rules, MapKit, rbx = ctx.Config, ctx.rules, ctx.mapKit, ctx.rbx
	local ArtWorld = ctx.artWorld

	local artDeps = {
		load = function(assetId) -- InsertService inline: init sits at Luau's 200 local registers
			return game:GetService("InsertService"):LoadAsset(assetId)
		end,
		parent = workspace,
		new = Instance.new,
		warn = warn,
	}
	-- A game's egg models (games/<slug>/assets/EggMeshes/<EggName>) stand at each hatch
	-- station when one matches the egg's name with spaces stripped; else the ball (#888).
	local eggStore = game:GetService("ReplicatedStorage"):FindFirstChild("EggMeshes")
	local world = World.build(Config, Rules, MapKit, rbx, workspace, function(name, at, root, into)
		local source = World.eggModel(eggStore, name)
		return source and ArtWorld.place(source:Clone(), name, 5, at, root, into, artDeps)
	end)
	-- Beside a hand-built map the side-game area moves to spec world.arcade; the zone gates
	-- go, since the map's own islands are the zones (Go lands there).
	local arcade = World.shift(Config, rbx)
	local spec: any = Config -- world is optional, so the sample game's Config type lacks it
	local hasArcade = spec.world ~= nil and spec.world.arcade ~= nil
	if hasArcade then
		world.root:PivotTo(arcade * world.root:GetPivot())
		for _, area in world.root.Zones:GetChildren() do
			local gate = area:FindFirstChild("Gate")
			if gate then
				gate:Destroy()
			end
		end
	end
	World.sky(Config, MapKit, rbx, game:GetService("Lighting"), workspace.Terrain)
	-- The next-buy teaser island floats above spawn (#888, first 60 seconds).
	World.nextIsland(Config, MapKit, rbx, world.root)
	-- Sky depth (#1168): far floating islands and drifting clouds round a hand-built map.
	for _, map in workspace:GetChildren() do
		if map ~= world.root and map:IsA("Model") and map:FindFirstChild("Zones") then
			require("./SkyDepth").dress(map, rbx, MapKit, spec.slug or "simulator", workspace)
		end
	end
	-- The fuse machine and enchant altar props carry the prompts the client panels open on.
	World.machines(Config, rbx, world.root, Rules.MACHINE_TEXT)
	-- "Go AFK" (#972): when the spec names the island place, the cloud's pad offers the hop.
	-- publish.afkPlaceId is optional, so read it untyped (the CI sample Config lacks it).
	local afkPlaceId = Config.publish and (Config.publish :: any).afkPlaceId
	if afkPlaceId and world.afk then
		require("./GoAfk").offer({
			rbx = rbx,
			teleport = ctx.teleport,
		}, world.afk, afkPlaceId, Rules.AFK.name, Rules.AFK_TEXT.go)
	end

	return {
		world = world,
		arcade = arcade,
		hasArcade = hasArcade,
		artDeps = artDeps,
		afkPlaceId = afkPlaceId,
	}
end

return WorldServer
