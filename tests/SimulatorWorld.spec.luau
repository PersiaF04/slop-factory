-- The simulator world (#723): every committed simulator game builds its plaza and zones.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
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

	for _, entry in games do
		t.test(
			`{entry.slug}: the world has its anchors, one area per zone, under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local world = World.build(entry.config, MapKit, roblox, workspace)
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
