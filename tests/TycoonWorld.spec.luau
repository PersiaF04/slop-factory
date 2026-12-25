-- The tycoon world (#737): every committed tycoon game builds its plaza, ground and sky.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/tycoon/src/shared/Rules")
local World = require("../templates/tycoon/src/server/World")

local function tycoonGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "tycoon" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = tycoonGames()
	t.test("there is at least one committed tycoon game", function()
		t.expect(#games > 0)
	end)

	for _, entry in games do
		t.test(`{entry.slug}: the world has its anchors, a walk per plot, under budget`, function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			local xs = {}
			for i = 1, entry.config.plots do
				xs[i] = Rules.plotOrigin(i)[1]
			end
			local world = World.build(entry.config, xs, MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root == world.root, "World is in the workspace")
			t.expect(root:FindFirstChild("Ground") ~= nil, "missing Ground")
			for _, name in { "Spawn", "NoticeBoard" } do
				t.expect(root.Plaza:FindFirstChild(name) ~= nil, `missing {name}`)
			end
			t.expect(root.Plaza.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
			for index = 1, entry.config.plots do
				t.expect(root:FindFirstChild(`Front{index}`) ~= nil, `missing Front{index}`)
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

		t.test(`{entry.slug}: the sky is a themed preset, not the default`, function()
			local game = roblox.Instance.new("DataModel")
			local lighting = game:GetService("Lighting")
			World.sky(entry.config, MapKit, roblox, lighting, nil)
			t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "missing Sky")
			t.expect(lighting:FindFirstChildOfClass("Atmosphere") ~= nil, "missing Atmosphere")
			t.expect(
				lighting.ClockTime == World.SKY[World.preset(entry.config.theme)].clock,
				"clock time comes from the theme's preset"
			)
		end)
	end
end
