-- The defence world (#729): every defence game builds its gate, portal and sky from the spec.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Kit = require("../templates/defense/src/shared/Kit")
local MapKit = require("../packages/framework/src/MapKit")
local World = require("../templates/defense/src/server/World")

local function defenseGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "defense" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = defenseGames()
	t.test("there is at least one committed defence game", function()
		t.expect(#games > 0)
	end)

	for _, entry in games do
		t.test(`{entry.slug}: the world has its anchors, one pad per spot, under budget`, function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			World.build(entry.config, Kit.layout(entry.config, MapKit), MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root ~= nil, "World is in the workspace")
			for _, name in { "Ground", "Path", "Portal", "Gate", "Props" } do
				t.expect(root:FindFirstChild(name) ~= nil, `missing {name}`)
			end
			t.expect(root.Portal.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
			for index = 1, #entry.config.map.spots do
				t.expect(root:FindFirstChild(`Spot{index}`) ~= nil, `missing Spot{index}`)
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
