-- The collector world (#728): every committed collector game builds its belt, plaza and sky.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Kit = require("../templates/collector/src/shared/Kit")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/collector/src/server/World")

local function collectorGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "collector" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = collectorGames()
	t.test("there is at least one committed collector game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a bright day, dark ones a dusk", function()
		t.expect(World.preset({ primary = "#ff922b" }) == "day")
		t.expect(World.preset({ primary = "#1b1e3c" }) == "dusk")
	end)

	for _, entry in games do
		t.test(
			`{entry.slug}: the world has its anchors, themed and under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local layout = Kit.layout(entry.config, MapKit, 4)
				local world = World.build(entry.config, MapKit, layout, roblox, workspace)
				local root = workspace:FindFirstChild("World")
				t.expect(root == world.root, "World is in the workspace")
				local belt = root:FindFirstChild("Belt")
				t.expect(belt == world.belt.Parent, "the belt model holds the conveyor")
				local last = layout.pads[#layout.pads]
				t.expect(
					math.abs(world.belt.Size.X - (last.x + 100)) < 1,
					"the belt spans the base row and then some"
				)
				local plaza = root:FindFirstChild("Plaza")
				t.expect(
					plaza and plaza:FindFirstChild("Spawn") ~= nil,
					"missing Spawn"
				)
				t.expect(plaza.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
				t.expect(
					root:FindFirstChild("Bases") == world.bases,
					"per-player base pads parent into World.Bases"
				)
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
				t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "the theme's sky is set")
				t.expect(
					lighting:FindFirstChildOfClass("Atmosphere") ~= nil,
					"the theme's atmosphere is set"
				)
				t.expect(terrain:FindFirstChildOfClass("Clouds") ~= nil, "procedural clouds")
			end
		)
	end
end
