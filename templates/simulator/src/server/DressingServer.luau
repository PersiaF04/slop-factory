-- Art dressing (#888, #1168, #1180): ArtWorld.start's map markers (the landings the zone
-- code and boards ask for) and the equipped pets that fly beside their owner — the 2-stud
-- generated balls, or a game's own 3-stud PetMeshes models when they match a pet id.
-- Moved out of init.server.luau, which sits at Luau's 200-local-register ceiling (#1756).
local DressingServer = {}

-- ctx: Config, artWorld (Framework.ArtWorld), worldKit (World), mapKit, markersKit
-- (Framework.Markers), rbx, players, artDeps, inventory, world (the built world, for the
-- anchor markers). Returns { markers, showPets }.
function DressingServer.start(ctx: any)
	local Config = ctx.Config
	local ArtWorld, World, MapKit = ctx.artWorld, ctx.worldKit, ctx.mapKit
	local rbx, Players, artDeps = ctx.rbx, ctx.players, ctx.artDeps

	local markers = ArtWorld.start(Config, artDeps, Players, task.spawn, function()
		return ctx.markersKit.anchors(World.anchors(Config, ctx.world))
	end)

	local artPets = ArtWorld.pets(Config, artDeps, 2, task.spawn) -- pet models, 2 studs like the balls
	-- A game's own pet models (games/<slug>/assets/PetMeshes/<petId>) come first, at 3
	-- studs: detailed generated critters read better a little bigger than the 2-stud balls.
	local petStore = game:GetService("ReplicatedStorage"):FindFirstChild("PetMeshes")
	local petModels = {
		make = function(id: string, at: any, root: any, into: any): any?
			local source = petStore and petStore:FindFirstChild(id)
			if not source then
				return artPets.make(id, at, root, into)
			end
			return ArtWorld.place(source:Clone(), id, 3, at, root, into, artDeps)
		end,
	}
	local function showPets(player: Player, data: any)
		if player.Character then -- equipped pets fly beside their owner
			local equipped, levels =
				ctx.inventory:equipped(data),
				World.levels(data.inventory, ctx.inventory.collection.byId)
			local pets =
				World.pets(Config, MapKit, rbx, player.Character, equipped, petModels, levels)
			if pets then
				World.own(pets, player)
			end
		end
	end

	return { markers = markers, showPets = showPets }
end

return DressingServer
