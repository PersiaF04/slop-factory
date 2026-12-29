-- The simulator world (#723): every committed simulator game builds its plaza and zones.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local ArtWorld = require("../packages/framework/src/ArtWorld")
local MapKit = require("../packages/framework/src/MapKit")
local Markers = require("../packages/framework/src/Markers")
local Rules = require("../templates/simulator/src/shared/Rules")
local Space = require("../templates/simulator/src/shared/Space")
local World = require("../templates/simulator/src/server/World")

local function simulatorGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "simulator" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = simulatorGames()
	t.test("there is at least one committed simulator game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a bright day, dark ones a dusk", function()
		t.expect(World.preset({ primary = "#4dabf7" }) == "day")
		t.expect(World.preset({ primary = "#1b1e3c" }) == "dusk")
	end)

	t.test(
		"a zone's spec scenery picks its props; without one the plain cycle stays (#852 H3)",
		function()
			local schema =
				serde.decode("json", fs.readFile("tools/factory/schemas/simulator.schema.json"))
			local enum = schema.properties.zones.items.properties.scenery.items.enum
			t.expect(
				table.concat(enum, ",") == table.concat(World.SCENERY_KINDS, ","),
				"schema = World"
			)
			local config = table.clone(games[1].config)
			config.zones = table.clone(config.zones)
			local parts = {
				JellyTree = "Jelly",
				NoodleCoral = "Noodle",
				MeatballBoulder = "Meatball",
				Toaster = "Toast",
				YarnBall = "Yarn",
				FaceStone = "Eye",
			}
			for kind, part in parts do
				config.zones[1] = table.clone(config.zones[1])
				config.zones[1].scenery = { kind }
				local zone =
					World.build(config, Rules, MapKit, roblox, nil).root.Zones[config.zones[1].id]
				t.expect(zone:FindFirstChild(part) ~= nil, `{kind} builds a {part}`)
				t.expect(
					zone:FindFirstChild("Crown") == nil and zone:FindFirstChild("Rock") == nil,
					kind
				)
			end
			config.zones[1].scenery = nil
			local plain =
				World.build(config, Rules, MapKit, roblox, nil).root.Zones[config.zones[1].id]
			t.expect(plain:FindFirstChild("Crown") ~= nil, "the first zone keeps its trees")
			local text = fs.readFile("games/kite-rush/spec.yaml")
			local bad = string.gsub(text, "bonus: 7,", "bonus: 7, scenery: [Castle],", 1)
			local _, errors = require("../tools/factory/spec").parse(bad, "simulator")
			t.expect(bad ~= text and errors and #errors > 0, "an unknown scenery kind is refused")
		end
	)

	t.test(
		"Kite Rush's first three zones stay plain; zones 4 to 8 are dressed (#852 H3)",
		function()
			local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
			for index, zone in config.zones do
				-- space zones (#977) build floating islands in part 2, not scenery fields
				t.expect((zone.scenery ~= nil) == (index > 3 and index <= 8), `{zone.id}`)
			end
			local zones = World.build(config, Rules, MapKit, roblox, nil).root.Zones
			t.expect(
				zones.reef:FindFirstChild("Noodle") or zones.reef:FindFirstChild("Meatball"),
				"reef"
			)
			t.expect(
				zones.starfall:FindFirstChild("FaceStone") ~= nil,
				"the Brainrot Core has faces"
			)
		end
	)

	-- Space islands (#977): each `space` zone's pad sits on the Space.islands plan, wears a
	-- halo ring, a rock cone and shards, and has no walkway — the Go button is the way up.
	t.test("space zones build as floating islands on the plan", function()
		local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
		local islands = Space.islands(config)
		t.expect(#islands > 0, "space zones in the spec")
		local built = World.build(config, Rules, MapKit, roblox, nil)
		local zones = built.root.Zones
		for _, island in islands do
			local area = zones:FindFirstChild(island.zone.id)
			t.expect(area ~= nil, island.zone.id)
			local ground = area and area:FindFirstChild("Ground")
			t.expect(ground ~= nil, `{island.zone.id} pad`)
			if ground then
				local p = ground.CFrame.Position
				t.expect(
					math.abs(p.X - island.x) < 0.01
						and math.abs(p.Y - (island.y - 1)) < 0.01
						and math.abs(p.Z - island.z) < 0.01,
					`{island.zone.id} pad on the plan`
				)
				-- the pad doubles as the ZoneSpawn landing CFrame: keep it axis-aligned
				-- so PivotTo doesn't tilt the character
				local _, _, _, r00 = ground.CFrame:GetComponents()
				t.expect(r00 == 1, `{island.zone.id} pad unrotated`)
			end
			t.expect(area:FindFirstChild("Walkway") == nil, `{island.zone.id}: no walkway`)
			t.expect(area:FindFirstChild("Rock1") ~= nil, `{island.zone.id}: rock underside`)
			t.expect(area:FindFirstChild("Ring") ~= nil, `{island.zone.id}: halo ring`)
			t.expect(area:FindFirstChild("Shard1") ~= nil, `{island.zone.id}: shards`)
			t.expect(built.pads[island.zone.id] == ground, `{island.zone.id}: ZoneSpawn pad`)
		end
		local walkways = 0
		for _, area in zones:GetChildren() do
			if area:FindFirstChild("Walkway") then
				walkways += 1
			end
		end
		t.expect(walkways == #config.zones - #islands, "walkways only between ground zones")
	end)

	-- (#1756) the arcade plaza grew 60 -> 108 across (>= 3x the area) and gained a signpost
	-- per minigame, paths and trees: everything stands on the disc, apart, facing spawn.
	t.test("Kite Rush's arcade plaza is 3x the area, every station on it and apart", function()
		local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
		local built = World.build(config, Rules, MapKit, roblox, nil)
		local plaza, radius = built.root.Plaza, World.PLAZA / 2
		t.expect(plaza.Floor.Size.Y == World.PLAZA and World.PLAZA ^ 2 >= 3 * 60 ^ 2, "3x")
		local minigames = require("../templates/simulator/src/shared/MinigameList").list(config, 0)
		local spots, signs = {}, 0
		for _, part in plaza:GetDescendants() do
			local p = part:IsA("BasePart") and part.CFrame.Position
			if p and not ({ Floor = 1, GrassRim = 1, Sand = 1, Rock = 1 })[part.Name] then
				local reach = math.sqrt(p.X ^ 2 + p.Z ^ 2) + math.max(part.Size.X, part.Size.Z) / 2
				t.expect(reach <= radius + 0.5, `{part.Name} on the disc ({reach})`)
				local face = (part.CFrame.LookVector * roblox.Vector3.new(1, 0, 1)).Unit
				local toward = roblox.Vector3.new(-p.X, 0, -p.Z).Unit
				t.expect(part.Name ~= "Board" or face:Dot(toward) > 0.99, "a board faces spawn")
				signs += if part.Name == "Board" then 1 else 0
				-- each station's footprint radius: no two may overlap
				local r = ({
					Spawn = 5.7,
					TrainSpot = 8.5,
					EggPedestal = 4.3,
					Counter = 5.4,
					Board = 3.5,
					Crown = 3.5,
				})[part.Name]
				if r then
					for _, other in spots do
						local gap = (other.p - p) * roblox.Vector3.new(1, 0, 1)
						t.expect(gap.Magnitude >= other.r + r, `{part.Name} clears {other.name}`)
					end
					table.insert(spots, { p = p, r = r, name = part.Name })
				end
			end
		end
		t.expect(signs == #minigames and signs > 4, `a signpost per minigame: {signs}`)
		local afk, ramp = Rules.AFK, built.root.AfkCloud.Ramp
		local near = -(afk.z + afk.size / 2)
		t.expect(near > radius and near - radius < 16, "the AFK cloud sits just off the back edge")
		local foot = ramp.CFrame * roblox.Vector3.new(0, 0, ramp.Size.Z / 2)
		t.expect(math.abs(foot.Z + radius) < 1.5 and foot.Y < 0.5, "the ramp leaves the rim")
		local Patchwork = require("../templates/simulator/src/server/Patchwork")
		t.expect(afk.size / 2 - afk.z <= Patchwork.PLAZA, "the quilt keeps the cloud clear")
		local race = World.race(config, MapKit, roblox, nil).pad
		t.expect(
			-race.CFrame.Position.X - race.Size.X / 2 > radius,
			"the race pad floats off the west edge"
		)
	end)

	t.test("egg stations use EggMeshes models when named, else the ball (#888)", function()
		local store = roblox.Instance.new("Folder")
		local mesh = roblox.Instance.new("Model")
		mesh.Name, mesh.Parent = "JiggleEgg", store
		t.expect(World.eggModel(store, "Jiggle Egg") == mesh, "spaces stripped")
		t.expect(World.eggModel(store, "Breeze Egg") == nil, "no match falls back")
		t.expect(World.eggModel(nil, "Jiggle Egg") == nil, "no store falls back")

		local config = table.clone(games[1].config)
		config.zones = table.clone(config.zones)
		config.zones[1] = table.clone(config.zones[1])
		config.zones[1].egg = { name = "Jiggle Egg", cost = 1 }
		local world = World.build(config, Rules, MapKit, roblox, nil, function()
			return true
		end)
		t.expect(world.root.Plaza.Egg.Transparency == 1, "placed model hides the ball")
		t.expect(
			world.root.Zones[config.zones[1].id].Egg.Transparency == 1,
			"a zone egg gets a station"
		)
		world = World.build(config, Rules, MapKit, roblox, nil, function()
			return nil
		end)
		t.expect(world.root.Plaza.Egg.Transparency == 0, "fallback keeps the ball")
	end)

	t.test("the defence tree mesh resolves inside the map's nested model (#1937)", function()
		local root = roblox.Instance.new("Folder")
		local model = roblox.Instance.new("Model")
		model.Name, model.Parent = "WindsweptAutumnTree_001", root
		local inner = roblox.Instance.new("Model")
		inner.Name, inner.Parent = "Roblox Generated Object", model
		local geom = roblox.Instance.new("MeshPart")
		geom.Name, geom.Parent = "body_geom", inner
		t.expect(World.treeMesh(root) == geom, "Model matched, mesh one level down")

		local bare = roblox.Instance.new("MeshPart")
		bare.Name, bare.Parent = "WindsweptAutumnTree_002", root
		t.expect(World.treeMesh(root) == geom, "a bare MeshPart is not the model")
		t.expect(World.treeMesh(roblox.Instance.new("Folder")) == nil, "no model falls back")
	end)

	t.test("each game seeds its own scenery", function()
		local config = table.clone(games[1].config)
		local function first(slug: string): any
			config.slug = slug
			local world = World.build(config, Rules, MapKit, roblox, nil)
			local zone = world.root.Zones:FindFirstChild(config.zones[1].id)
			return zone:FindFirstChild("Trunk").CFrame.Position
		end
		t.expect(first("a-game") == first("a-game") and first("a-game") ~= first("b-game"))
	end)

	t.test("without a map, EnterZone lands on each zone's built ground (#755)", function()
		local config = games[1].config
		local built = World.build(config, Rules, MapKit, roblox, nil)
		local markers = Markers.anchors(World.anchors(config, built))
		t.expect(markers.get("Spawn") == built.root.Plaza.Spawn, "Spawn anchor")
		t.expect(markers.get("TrainPad") == built.root.Plaza.TrainSpot, "TrainPad anchor")
		for _, zone in config.zones do
			local landing = ArtWorld.landing(markers, config.zones, zone.id)
			t.expect(landing == built.pads[zone.id].CFrame, `{zone.id} lands on its ground`)
		end
	end)

	t.test("equipped pets fly on strings beside their owner and follow equip changes", function()
		local config = games[1].config
		local character = roblox.Instance.new("Model")
		local root = roblox.Instance.new("Part")
		root.Name, root.Parent = "HumanoidRootPart", character
		local pets = config.collection.collectibles
		local levels = World.levels({
			a = { id = pets[1].id, equipped = true, form = "golden", enchant = "luck" },
			b = { id = pets[3].id, equipped = false },
			c = { id = "retired", equipped = true },
		}, { [pets[1].id] = pets[1], [pets[3].id] = pets[3] })
		t.expect(#levels == 1 and levels[1] == 3, "known equipped items' levels only")
		World.pets(config, MapKit, roblox, character, { pets[1], pets[2] }, nil, { 3 })
		local shown = character.Pets:GetChildren()
		t.expect(#shown == 2 and character.Pets:FindFirstChild(pets[2].id) ~= nil)
		for _, pet in shown do
			local slot = root:FindFirstChild(`PetSlot{pet:GetAttribute("Slot")}`)
			t.expect(pet:FindFirstChildOfClass("WeldConstraint") == nil, "not welded: it trails")
			t.expect(
				pet.AlignPosition.Attachment1 == slot and pet.AlignOrientation.Attachment1 == slot
			)
			-- The rope is hidden (12-27: a slack rope hangs through the floor); a Beam draws it.
			t.expect(pet.AlignPosition.Attachment0 == pet.Follow and not pet.RopeConstraint.Visible)
			t.expect(pet.String.Attachment1 == pet.Follow, "the string runs to the pet")
			t.expect(
				slot.Position == slot:GetAttribute("Rest") and pet:FindFirstChild("Plate") ~= nil
			)
			t.expect(pet.RopeConstraint.Length > slot.Position.Magnitude, "a slack string")
		end
		t.expect(character.Pets[pets[1].id]:GetAttribute("Level") == 3, "the server's level")
		t.expect(character.Pets[pets[2].id]:GetAttribute("Level") == 1, "level 1 by default")
		World.pets(config, MapKit, roblox, character, { pets[1] })
		t.expect(#character:GetChildren() == 2 and #character.Pets:GetChildren() == 1)
		t.expect(root:FindFirstChild("PetSlot2") == nil, "old slots go with their pets")
		World.pets(config, MapKit, roblox, character, {})
		t.expect(character:FindFirstChild("Pets") == nil, "unequipping all clears them")
		local models = { -- ArtWorld.pets: the first pet has a generated model
			make = function(id, _, _, into)
				local art = if id == pets[1].id then roblox.Instance.new("Part") else nil
				if art then
					art.Name, art.Parent = "Model", into
				end
				return art
			end,
		}
		World.pets(config, MapKit, roblox, character, { pets[1], pets[2] }, models)
		t.expect(
			character.Pets:FindFirstChild("Model"):FindFirstChild("String") ~= nil,
			"art on a string"
		)
		t.expect(character.Pets:FindFirstChild(pets[2].id) ~= nil, "no art: the ball")
		local art = roblox.Instance.new("Model") -- ArtWorld.place welds every part to the root
		local hang, wing = roblox.Instance.new("Part"), roblox.Instance.new("Part")
		for _, part in { hang, wing } do
			local weld = roblox.Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent, part.Parent = root, part, part, art
		end
		models.make = function(_, _, _, into)
			art.Parent = into
			return hang
		end
		World.pets(config, MapKit, roblox, character, { pets[1] }, models)
		t.expect(
			hang:FindFirstChild("WeldConstraint") == nil and hang:FindFirstChild("AlignPosition")
		)
		t.expect(wing.WeldConstraint.Part0 == hang, "the art rides its own hang part")
		t.expect(art:GetAttribute("Slot") == 1, "the model, not its part, carries the stamps")
	end)

	t.test("the storm piñata cloud sits in the map tree and bursts scatter orbs (#888)", function()
		local config = games[1].config
		local world = World.build(config, Rules, MapKit, roblox, nil)
		local cloud = World.pinata(config, MapKit, roblox, world.root)
		t.expect(world.root.Minigames.StormPinata == cloud, "the cloud is under Minigames")
		t.expect(cloud.PrimaryPart.Name == "Pinata", "the piñata hangs under the lumps")
		local orbs = World.orbs(config, MapKit, roblox, cloud, 10, 1)
		t.expect(#orbs == 10 and orbs[1].Parent == world.root.Minigames, "a burst scatters 10")
		local again = World.orbs(config, MapKit, roblox, cloud, 10, 2)
		t.expect(again[1].CFrame.Position ~= orbs[1].CFrame.Position, "each round reseeds")
		-- #1756 upscale: a dozen lumps ~50 studs across (was 5 over ~28); a 30-orb burst fills
		-- the 3x field, its seeded cloud offset keeping it off the Meadow Hub (bbox x <= 433).
		local lumps, lo, hi = 0, math.huge, -math.huge
		for _, part in cloud:GetChildren() do
			if part.Name:match("^Lump") then
				lumps += 1
				lo, hi = math.min(lo, part.CFrame.Position.X), math.max(hi, part.CFrame.Position.X)
			end
		end
		t.expect(lumps == World.CLOUD.lumps and lumps >= 12, "a dozen lumps")
		t.expect(hi - lo > 16 and hi - lo <= World.CLOUD.spread, "spread over twice the old 16")
		local wide, near = World.orbs(config, MapKit, roblox, cloud, 30, 3), math.huge
		local x0, x1 = math.huge, -math.huge
		for _, orb in wide do
			x0, x1 = math.min(x0, orb.CFrame.Position.X), math.max(x1, orb.CFrame.Position.X)
			near = math.min(near, 500 + orb.CFrame.Position.X) -- once shifted to the arcade's x 500
		end
		t.expect(#wide == 30 and x1 - x0 > 60, "the burst spans past the old 60-stud field")
		t.expect(near > 433, "the burst stays east of the Meadow Hub")
	end)

	t.test("a gust window hangs a vast star field by the plaza (#888, #1756)", function()
		local config
		for _, g in games do
			config = if g.slug == "kite-rush" then g.config else config
		end
		local field = roblox.Instance.new("Folder")
		local count = Rules.starCount(config)
		local stars = World.stars(config, MapKit, roblox, field, count, 3)
		t.expect(count == 120 and #stars == count and stars[1].Parent == field, "120 stars")
		-- Corrected (#1756): stars were unanchored with a -5 velocity, which gravity overrode
		-- (they free-fell out of the band in ~3 s); now anchored, so they hold the band.
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, star in stars do
			local p = star.CFrame.Position
			t.expect(star.Anchored and not star.CanCollide, "anchored, non-colliding")
			t.expect(p.Y >= 160 and p.Y <= 313, "the 60..213 band over the arcade's y 100")
			x0, x1, z0, z1 =
				math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
		-- Was a 110-stud square: the field now spans >= 190 each way (>= 3x the area), clear of
		-- the Meadow Hub's east edge (x 433).
		t.expect(x1 - x0 >= 190 and z1 - z0 >= 190 and x0 > 433, "vast, clear of the hub")
	end)

	t.test("each zone builds its own seeded sky course ending at a chest (#888)", function()
		local config = games[1].config
		local world = World.build(config, Rules, MapKit, roblox, nil)
		for _, zone in config.zones do
			local course = world.root.Zones[zone.id].SkyObby
			-- #1756 O3: 21 steps (was 7) + 7 checkpoint rims + 4 detour hops + 3 shortcut pads
			t.expect(course ~= nil and #course:GetChildren() == 36, `{zone.id}: 35 pads + chest`)
			local lo, hi, pad = { 1e9, 1e9 }, { -1e9, -1e9 }, world.pads[zone.id].CFrame.Position
			for k = 1, 21 do
				local step = course:FindFirstChild(`Step{k}`).CFrame.Position
				lo, hi =
					{ math.min(lo[1], step.X), math.min(lo[2], step.Z) },
					{ math.max(hi[1], step.X), math.max(hi[2], step.Z) }
				t.expect(
					k == 1 or step.Y > course[`Step{k - 1}`].CFrame.Position.Y,
					`Step{k} climbs`
				)
				t.expect(
					(course:FindFirstChild(`Rim{k}`) ~= nil) == (k % 3 == 0),
					`Rim{k}: every 3rd`
				)
				-- the course stays in its own zone's slot, so it never meets a neighbour's
				t.expect(math.abs(step.X - pad.X) < World.STEP.x / 2 - 20, `{zone.id} Step{k} slot`)
			end
			-- 3x the old ~28 x 34 footprint (area): both spans past 1.75x linear
			t.expect(hi[1] - lo[1] > 60 and hi[2] - lo[2] > 60, `{zone.id}: a vast climb`)
			local from, to = course.Step11.CFrame.Position, course.Step12.CFrame.Position
			for n = 1, 3 do -- the shortcut: smaller pads between Step11 and Step12 only
				local cut = course[`Shortcut{n}`]
				t.expect(
					cut.Size.Z < course.Step11.Size.Z
						and cut.CFrame.Position.Y > from.Y
						and cut.CFrame.Position.Y < to.Y
				)
			end
			local chest = world.chests[zone.id]
			t.expect(chest.Name == "ObbyChest" and chest:GetAttribute("Zone") == zone.id)
			t.expect(
				chest:FindFirstChildOfClass("BillboardGui") ~= nil,
				`{zone.id}: the chest carries its Obby Chest label`
			)
		end
		local a = world.chests[config.zones[1].id].CFrame.Position
		local b = world.chests[config.zones[2].id].CFrame.Position
		t.expect(a ~= b, "each zone's chest lands somewhere different")
	end)

	t.test("the race course seeds lane hazards, boost rings and a finish (#888)", function()
		local config = games[1].config
		local world = World.build(config, Rules, MapKit, roblox, nil)
		local race = World.race(config, MapKit, roblox, world.root)
		t.expect(world.root.Race == race.model, "the course sits in the map tree")
		t.expect(race.pad.Name == "RacePad", "the lobby pad floats off the plaza")
		t.expect(
			race.model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Persistent,
			"the client waits on RacePad before the HUD mounts, so the course always streams"
		)
		t.expect(#race.obstacles > 5 and #race.rings > 3, "hazards and rings down the course")
		for _, o in race.obstacles do
			t.expect(o.lane >= 1 and o.lane <= 3 and o.alt >= 0 and o.alt <= 2)
			t.expect(o.dist > 0 and o.dist < 1500 and o.node.Parent == race.model)
		end
		t.expect(race.finish.Name == "Finish" and race.finish.Parent == race.model)
		t.expect(
			race.model:GetAttribute("LaneStep") == 10 and race.model:GetAttribute("Course") == 1500,
			"the client reads track steps off the model"
		)
		local again = World.race(config, MapKit, roblox, nil)
		t.expect(
			again.obstacles[1].dist == race.obstacles[1].dist,
			"the seed makes the same course every build"
		)
	end)

	t.test("the teaser island gates the first paid zone above spawn (#888)", function()
		local config = table.clone(games[1].config)
		local island = World.nextIsland(config, MapKit, roblox, nil)
		t.expect(island.Name == "NextIsland", "the island model")
		local zone = config.zones[2]
		t.expect(island:GetAttribute("Zone") == zone.id, "the first paid zone's id")
		local sign = island.GateSign:FindFirstChildOfClass("BillboardGui").TextLabel.Text
		t.expect(
			string.find(sign, tostring(zone.cost), 1, true) ~= nil
				and string.find(sign, zone.name, 1, true) ~= nil,
			sign
		)
		t.expect(
			island.Lintel.Transparency > 0 and island.Lintel.Transparency < 1,
			"see-through gate"
		)
		local y = island.Ground.CFrame.Position.Y
		t.expect(y >= 100, `the island floats ({y})`)
		local again = World.nextIsland(config, MapKit, roblox, nil)
		t.expect(
			again.Ground.CFrame == island.Ground.CFrame,
			"the seed makes the same island every build"
		)
		config.zones = { { id = "free", name = "Free", cost = 0, bonus = 0 } }
		t.expect(World.nextIsland(config, MapKit, roblox, nil) == nil, "nothing left to tease")
	end)

	t.test("the fuse machine and enchant altar carry the panels' prompts (#888)", function()
		local config = table.clone(games[1].config)
		local machines = World.machines(config, roblox, nil, Rules.MACHINE_TEXT)
		t.expect(machines ~= nil, "the spec has both blocks")
		local fuse = machines.Drum:FindFirstChildOfClass("ProximityPrompt")
		local altar = machines.Shard:FindFirstChildOfClass("ProximityPrompt")
		t.expect(
			fuse.Name == "FuseMachine" and altar.Name == "EnchantAltar",
			"the panels trigger by prompt name"
		)
		t.expect(
			fuse.Enabled == false and altar.Enabled == false,
			"off until the client panels ship"
		)
		local empty = World.machines({}, roblox, nil, Rules.MACHINE_TEXT)
		t.expect(empty == nil, "no spec blocks, no machines")
		config.enchant = nil
		local fuseOnly = World.machines(config, roblox, nil, Rules.MACHINE_TEXT)
		t.expect(
			fuseOnly:FindFirstChild("Shard") == nil and fuseOnly.Drum ~= nil,
			"a missing block builds only its side"
		)
	end)

	for _, entry in games do
		t.test(
			`{entry.slug}: the world has its anchors, one area per zone, under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local world = World.build(entry.config, Rules, MapKit, roblox, workspace)
				local root = workspace:FindFirstChild("World")
				t.expect(root == world.root, "World is in the workspace")
				for _, name in { "Spawn", "TrainSpot", "EggPedestal", "ShopStand" } do
					t.expect(root.Plaza:FindFirstChild(name) ~= nil, `missing {name}`)
				end
				t.expect(root.Plaza.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
				local sign = root.Plaza.Egg:FindFirstChildOfClass("BillboardGui")
				t.expect(
					sign and sign.StudsOffset.Y > root.Plaza.Egg.Size.Y / 2,
					"egg sign clears it"
				)
				local zones = root.Zones:GetChildren()
				t.expect(#zones == #entry.config.zones, `{#zones} zones`)
				local lastY = -math.huge
				for index, zone in entry.config.zones do
					local area = root.Zones:FindFirstChild(zone.id)
					t.expect(
						area and area:GetAttribute("Zone") == zone.id,
						`missing zone {zone.id}`
					)
					-- Each prop's root part, and how many it has (a noodle coral is five strands).
					local roots = {
						Tree = { "Trunk", 1 },
						Rock = { "Rock", 1 },
						Crystal = { "Crystal", 1 },
						JellyTree = { "JellyStalk", 1 },
						NoodleCoral = { "Noodle", 5 },
						MeatballBoulder = { "Meatball", 1 },
						Toaster = { "Toaster", 1 },
						YarnBall = { "Yarn", 1 },
						FaceStone = { "FaceStone", 1 },
					}
					local kinds = zone.scenery or { World.PROPS[(index - 1) % #World.PROPS + 1] }
					local props = 0
					for _, part in area:GetChildren() do
						for _, kind in kinds do
							props += if part.Name == roots[kind][1] then 1 / roots[kind][2] else 0
						end
					end
					local named = table.concat(kinds, "/")
					-- space zones (#977) wear shards, not the prop scatter (SimulatorSpace)
					if not zone.space then
						t.expect(
							math.abs(props - World.SCENERY) < 1e-9,
							`{zone.id} has {props} {named} props`
						)
					end
					local y = world.pads[zone.id].CFrame.Position.Y
					t.expect(y > lastY, `zone {index} climbs above the one before`)
					lastY = y
					local label =
						area.Gate.Arch:FindFirstChildOfClass("BillboardGui").TextLabel.Text
					t.expect(
						zone.cost == 0 or string.find(label, tostring(zone.cost), 1, true),
						label
					)
				end
				local parts = 0
				for _, item in root:GetDescendants() do
					if item:IsA("BasePart") then
						parts += 1
						t.expect(item.Anchored, `{item:GetFullName()} is anchored`)
					end
				end
				t.expect(parts > 0 and parts < 5000, `{parts} parts`)
				local lighting, terrain =
					game:GetService("Lighting"), roblox.Instance.new("Terrain")
				World.sky(entry.config, MapKit, roblox, lighting, terrain)
				local preset = World.SKY[World.preset(entry.config.theme)]
				t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "no Sky")
				t.expect(lighting:FindFirstChildOfClass("Atmosphere") ~= nil, "no Atmosphere")
				t.expect(terrain:FindFirstChildOfClass("Clouds") ~= nil, "no Clouds")
				t.expect(lighting.ClockTime == preset.clock, "the theme's time of day")
			end
		)
	end
end
