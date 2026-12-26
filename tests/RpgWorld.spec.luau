-- The rpg world (#735): every committed rpg game builds its world from its spec, with its
-- named anchors (town, board, NPCs, zones, dungeons), grass under every place the spec names,
-- anchored and under the part budget.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/rpg/src/server/World")

local function rpgGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "rpg" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = rpgGames()
	t.test("there is at least one committed rpg game", function()
		t.expect(#games > 0)
	end)

	for _, entry in games do
		local config = entry.config
		t.test(`{entry.slug}: the world has its anchors, on grass, under budget`, function()
			local workspace = roblox.Instance.new("DataModel"):GetService("Workspace")
			local world = World.build(config, MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root == world.root, "World is in the workspace")
			t.expect(root.Town.Spawn:IsA("SpawnLocation") and world.spawn == root.Town.Spawn)
			t.expect(root.Town:FindFirstChild("QuestBoard"), "missing QuestBoard")
			for _, npc in config.npcs do
				t.expect(root.Npcs:FindFirstChild(npc.id), `missing NPC {npc.id}`)
			end
			-- A clearing per zone holds its enemy ring; each dungeon has a gate and an arena
			-- floor under the arena point and the boss spot, 24 studs in.
			local function under(part: any, point: { number }, offset: number): boolean
				local p = part.CFrame:PointToObjectSpace(roblox.Vector3.new(table.unpack(point)))
				return math.abs(p.X) + offset < part.Size.X / 2
					and math.abs(p.Z) + offset < part.Size.Z / 2
			end
			for _, zone in config.zones do
				local area = root.Zones:FindFirstChild(zone.id)
				t.expect(area and area:GetAttribute("Zone") == zone.id, `missing zone {zone.id}`)
				t.expect(
					under(area.Clearing, zone.origin, 20),
					`{zone.id}: the ring is off the clearing`
				)
			end
			for _, dungeon in config.dungeons do
				local keep = root.Dungeons:FindFirstChild(dungeon.id)
				t.expect(keep and keep:FindFirstChild("Gate"), `missing gate for {dungeon.id}`)
				t.expect(
					under(keep.Arena.Floor, dungeon.arena, 24),
					`{dungeon.id}: the boss is off the arena`
				)
			end
			-- Every spec origin stands over the ground part.
			local ground = root.Ground
			local half = ground.Size / 2
			local places = { config.board }
			for _, list in { config.npcs, config.pickups, config.zones, config.dungeons } do
				table.move(list, 1, #list, #places + 1, places)
			end
			for _, place in places do
				local p =
					ground.CFrame:PointToObjectSpace(roblox.Vector3.new(table.unpack(place.origin)))
				t.expect(
					math.abs(p.X) < half.X and math.abs(p.Z) < half.Z,
					`{place.id or place.name} is off the ground`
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
		end)
	end

	-- The arena is walled (Devin Review on #781): the server must let players out and must not
	-- leave a finished run's boss behind for the next one.
	t.test(
		"the server returns arena survivors to the gate and retires ended runs' bosses",
		function()
			local server = fs.readFile("templates/rpg/src/server/init.server.luau")
			local function has(text: string): boolean
				return string.find(server, text, 1, true) ~= nil
			end
			t.expect(
				has("near(player, vector(each.arena), World.ARENA)"),
				"a way out after the boss"
			)
			t.expect(
				has("CFrame.new(vector(each.origin) - Vector3.new(0, 0, 6))"),
				"back to the gate"
			)
			-- Devin Review on #811: a win must not eject a player whose own run is still going.
			t.expect(has("if not running(member) then"), "other runs stay in the arena")
			-- Devin Review on #833: leaving a run must never strand its owner in the arena.
			t.expect(has("string.format(Hud.TEXT.leaveArena, dungeon.name)"), "a door out")
			t.expect(has("toGate(player)"), "leaving the party mid-run leaves the arena too")
			local _, retires = string.gsub(server, "retire%(player%)", "")
			t.expect(
				retires == 5,
				`re-entry, the door, leaving the party or game, respawning: {retires}`
			)
			t.expect(has("if not reviving[player] then"), "a Revive keeps the run")
		end
	)

	t.test("a light theme gets an afternoon, a dark one a dusk", function()
		t.expect(World.preset({ primary = "#facc15" }) == "day")
		t.expect(World.preset({ primary = "#0e7490" }) == "dusk")
	end)

	for _, entry in games do
		t.test(`{entry.slug}: a themed sky, atmosphere and clouds, not the default`, function()
			local game = roblox.Instance.new("DataModel")
			local lighting = game:GetService("Lighting")
			local terrain = roblox.Instance.new("Terrain")
			World.sky(entry.config, MapKit, roblox, lighting, terrain)
			local preset = World.SKY[World.preset(entry.config.theme)]
			t.expect(math.abs(lighting.ClockTime - preset.clock) < 0.01, "the preset's time of day")
			t.expect(lighting:FindFirstChildOfClass("Sky"), "a Sky")
			local atmosphere = lighting:FindFirstChildOfClass("Atmosphere")
			local density = atmosphere and math.abs(atmosphere.Density - preset.density) < 0.01
			t.expect(density, "the preset's Atmosphere")
			-- Decay, the accent tint, renders only with Haze and Glare above 0.
			t.expect(atmosphere.Haze > 0 and atmosphere.Glare > 0, "the accent decay shows")
			t.expect(terrain:FindFirstChildOfClass("Clouds"), "procedural clouds")
		end)
	end
end
