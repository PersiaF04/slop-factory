-- The rng world (#734): every committed rng game builds its plaza, shrine and sky.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/rng/src/server/World")

local function rngGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "rng" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = rngGames()
	t.test("there is at least one committed rng game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a bright day, dark ones a dusk", function()
		t.expect(World.preset({ primary = "#7048e8" }) == "dusk")
		t.expect(World.preset({ primary = "#ffe066" }) == "day")
	end)

	for _, entry in games do
		t.test(`{entry.slug}: the plaza has its anchors and one crystal per rarity`, function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			local world = World.build(entry.config, MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root == world.root, "World is in the workspace")
			t.expect(root.Plaza.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
			t.expect(root.Plaza.Shrine:FindFirstChild("RollOrb") ~= nil, "missing RollOrb")
			for _, rarity in entry.config.collection.rarities do
				t.expect(
					root.Plaza.Rarities:FindFirstChild(`Crystal_{rarity.name}`) ~= nil,
					`missing Crystal_{rarity.name}`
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
		t.test(`{entry.slug}: the theme sets a Sky and Atmosphere`, function()
			local game = roblox.Instance.new("DataModel")
			local lighting = game:GetService("Lighting")
			World.sky(entry.config, MapKit, roblox, lighting, roblox.Instance.new("Terrain"))
			t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "no Sky")
			t.expect(lighting:FindFirstChildOfClass("Atmosphere") ~= nil, "no Atmosphere")
		end)
	end
end
