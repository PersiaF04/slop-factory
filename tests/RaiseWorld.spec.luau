-- The raise world (#733): every committed raise game builds its meadow and named stations.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/raise/src/server/World")

local function raiseGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "raise" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = raiseGames()
	t.test("there is at least one committed raise game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a morning, dark ones a sunset", function()
		t.expect(World.preset({ primary = "#ffd8a8" }) == "morning")
		t.expect(World.preset({ primary = "#1b1e3c" }) == "sunset")
	end)

	for _, entry in games do
		t.test(
			`{entry.slug}: stations, a crate and hanger each, scenery, sky, under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local world = World.build(entry.config, MapKit, roblox, workspace)
				local root = workspace:FindFirstChild("World")
				t.expect(root == world.root, "World is in the workspace")
				t.expect(root.Stations.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
				for name in World.STATIONS do
					t.expect(root.Stations:FindFirstChild(name) ~= nil, `missing {name}`)
				end
				for _, item in entry.config.items do
					local crate = root.Stations.Pantry:FindFirstChild(item.id)
					t.expect(
						crate and crate:GetAttribute("Item") == item.id,
						`no crate for {item.id}`
					)
				end
				for _, accessory in entry.config.accessories do
					local hanger = root.Stations.Wardrobe:FindFirstChild(accessory.id)
					t.expect(
						hanger and hanger:GetAttribute("Accessory") == accessory.id,
						`no hanger for {accessory.id}`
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
				-- Seeded scenery, clear of every station, and the theme's sky.
				t.expect(#root.Scenery:GetChildren() >= World.SCENERY, "too little scenery")
				for _, prop in root.Scenery:GetChildren() do
					local at = prop.CFrame.Position
					for name, spot in World.STATIONS do
						local d = math.sqrt((at.X - spot[1]) ^ 2 + (at.Z - spot[2]) ^ 2)
						t.expect(d > 10, `{prop.Name} stands in the {name}`)
					end
				end
				local lighting = game:GetService("Lighting")
				local terrain = roblox.Instance.new("Terrain")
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
