-- The obby world (#732): every committed obby game builds its course, pads and sky.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/obby/src/shared/Rules")
local Kit = require("../templates/obby/src/shared/Kit")
local World = require("../templates/obby/src/server/World")

local function obbyGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "obby" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = obbyGames()
	t.test("there is at least one committed obby game", function()
		t.expect(#games > 0)
	end)

	t.test("light theme colours get a bright day, dark ones a dusk", function()
		t.expect(World.preset({ primary = "#845ef7" }) == "day")
		t.expect(World.preset({ primary = "#1b1e3c" }) == "dusk")
	end)

	for _, entry in games do
		t.test(
			`{entry.slug}: the course has its checkpoints, one stage each, under budget`,
			function()
				local game = roblox.Instance.new("DataModel")
				local workspace = game:GetService("Workspace")
				local world = World.build(entry.config, Rules, Kit, MapKit, roblox, workspace)
				local root = workspace:FindFirstChild("Course")
				t.expect(root == world.root, "Course is in the workspace")
				local total = #entry.config.stages
				for number = 1, total + 1 do
					local pad = root:FindFirstChild(`Checkpoint{number}`)
					t.expect(pad ~= nil, `missing Checkpoint{number}`)
					t.expect(pad:IsA("SpawnLocation"), "Checkpoint is a SpawnLocation")
					t.expect(pad == world.pads[number], "pad is keyed by number")
				end
				local lastY = -math.huge
				for index = 2, total do
					local y = world.pads[index].Position.Y
					t.expect(y > lastY, `checkpoint {index} climbs above the one before`)
					lastY = y
				end
				local parts = 0
				for _, item in root:GetDescendants() do
					if item:IsA("BasePart") then
						parts += 1
						t.expect(item.Anchored, `{item:GetFullName()} is anchored`)
					end
				end
				t.expect(parts > 0 and parts < 5000, `{parts} parts`)
			end
		)
		t.test(`{entry.slug}: the theme sets a Sky and Atmosphere`, function()
			local game = roblox.Instance.new("DataModel")
			local lighting = game:GetService("Lighting")
			World.sky(entry.config, MapKit, roblox, lighting, roblox.Instance.new("Terrain"))
			t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, "no Sky")
			t.expect(lighting:FindFirstChildOfClass("Atmosphere") ~= nil, "no Atmosphere")
		end)
	end
end
