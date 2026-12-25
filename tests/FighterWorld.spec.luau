-- The fighter world (#730): every committed fighter game builds its dojo, arena and ring.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/fighter/src/server/World")

local function fighterGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "fighter" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = fighterGames()
	t.test("there is at least one committed fighter game", function()
		t.expect(#games > 0)
	end)

	t.test("a light theme gets a bright day, a dark one a dusk", function()
		t.expect(World.preset({ primary = "#f08c00" }) == "day")
		t.expect(World.preset({ primary = "#1864ab" }) == "dusk")
	end)

	for _, entry in games do
		t.test(`{entry.slug}: the world has its named anchors, anchored, under budget`, function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			local world = World.build(entry.config, MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root == world.root, "World is in the workspace")
			t.expect(root.Dojo.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
			t.expect(root.Dojo:FindFirstChild("GearRack") ~= nil, "missing GearRack")
			for _, stat in entry.config.stats do
				local station = root.Dojo:FindFirstChild(`Train_{stat}`)
				t.expect(station and world.stations[stat].Parent == station, `missing {stat}`)
				local sign = station.Dummy:FindFirstChildOfClass("BillboardGui")
				t.expect(sign and sign.TextLabel.Text == stat, `{stat} station is labelled`)
			end
			local pedestal = root.RaidArena:FindFirstChild("BossPedestal")
			t.expect(pedestal == world.pedestal, "missing BossPedestal")
			t.expect(pedestal.CFrame.Y > root.Dojo.Floor.CFrame.Y, "the arena is raised")
			local corners = 0
			for _, part in root.DuelRing:GetChildren() do
				corners += if part.Name == "Corner" then 1 else 0
			end
			t.expect(root.DuelRing.Ring == world.ring and corners == 4, "ring with four posts")
			local walk = root.DuelRing:FindFirstChild("Walkway")
			local gap = world.ring.CFrame.X - world.ring.Size.X / 2 - root.Dojo.Floor.Size.X / 2
			t.expect(walk and walk.Size.Z >= gap, "a walkway bridges the courtyard and the ring")
			for _, part in root.DuelRing:GetChildren() do
				local west = world.ring.CFrame.X - world.ring.Size.X / 2
				local blocks = part.Name == "Rope" and math.abs(part.CFrame.X - west) < 1
				t.expect(not blocks, "no rope across the walkway's end")
			end
			t.expect(#root.Dojo.Props:GetChildren() > 0, "seeded lanterns and rocks")
			local parts = 0
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					parts += 1
					t.expect(item.Anchored, `{item:GetFullName()} is anchored`)
				end
			end
			t.expect(parts > 0 and parts < 5000, `{parts} parts`)
			local lighting, terrain = game:GetService("Lighting"), roblox.Instance.new("Terrain")
			World.sky(entry.config, MapKit, roblox, lighting, terrain)
			t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "no Sky")
			t.expect(lighting:FindFirstChildOfClass("Atmosphere") ~= nil, "no Atmosphere")
			t.expect(terrain:FindFirstChildOfClass("Clouds") ~= nil, "no Clouds")
			local preset = World.SKY[World.preset(entry.config.theme)]
			t.expect(lighting.ClockTime == preset.clock, "the theme's time of day")
		end)
	end
end
