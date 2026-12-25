-- The grow world (#731): every committed grow game builds its commons, plots model and sky.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/grow/src/server/World")

local function growGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "grow" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = growGames()
	t.test("there is at least one committed grow game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a bright day, dark ones a dusk", function()
		t.expect(World.preset({ primary = "#4dabf7" }) == "day")
		t.expect(World.preset({ primary = "#5f3dc4" }) == "dusk")
	end)

	for _, entry in games do
		t.test(
			`{entry.slug}: the world has its anchors, themed and under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local world = World.build(entry.config, MapKit, roblox, workspace)
				local root = workspace:FindFirstChild("World")
				t.expect(root == world.root, "World is in the workspace")
				local commons = root:FindFirstChild("Commons")
				t.expect(commons and commons:FindFirstChild("Spawn") ~= nil, "missing Spawn")
				t.expect(
					commons.Spawn:IsA("SpawnLocation"),
					"Spawn is a SpawnLocation"
				)
				for _, name in { "SeedShop", "SellCart", "CompostHeap" } do
					t.expect(commons:FindFirstChild(name) ~= nil, `missing {name}`)
				end
				t.expect(
					root:FindFirstChild("Plots") == world.plots,
					"per-player plots parent into World.Plots"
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
