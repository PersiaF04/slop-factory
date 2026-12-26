-- The tame world (#736): every committed tame game builds its camp and one gated meadow per
-- zone on the server's zone origins, scenery clear of the wild spawns, anchored and under the
-- part budget, and a sky preset per theme.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/tame/src/shared/Rules")
local World = require("../templates/tame/src/server/World")

local function tameGames(): { { slug: string, config: any } }
	local found = {}
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "tame" then
			local source = fs.readFile(`games/{slug}/Config.luau`)
			table.insert(found, { slug = slug, config = luau.load(source)() })
		end
	end
	return found
end

return function(t)
	local games = tameGames()
	t.test("there is at least one committed tame game", function()
		t.expect(#games > 0)
	end)

	for _, entry in games do
		t.test(`{entry.slug}: the camp and one gated meadow per zone, under budget`, function()
			local game = roblox.Instance.new("DataModel")
			local workspace = game:GetService("Workspace")
			local world = World.build(entry.config, Rules, MapKit, roblox, workspace)
			local root = workspace:FindFirstChild("World")
			t.expect(root == world.root, "World is in the workspace")
			for _, name in { "Spawn", "Den", "LureStall", "Signpost", "Path" } do
				t.expect(root.Camp:FindFirstChild(name) ~= nil, `missing {name}`)
			end
			t.expect(root.Camp.Spawn:IsA("SpawnLocation"), "Spawn is a SpawnLocation")
			t.expect(#root.Zones:GetChildren() == #entry.config.zones, "one meadow per zone")
			for index, zone in entry.config.zones do
				local area = root.Zones:FindFirstChild(zone.id)
				t.expect(area and area:GetAttribute("Zone") == zone.id, `missing zone {zone.id}`)
				t.expect(area:FindFirstChild("Gate") and area.Gate:FindFirstChild("Arch"), "gate")
				t.expect(index == 1 or area:FindFirstChild("Bridge"), `{zone.id} has no bridge`)
				-- Wild creatures spawn around the zone origin, so the meadow must sit on it.
				local origin, pad = Rules.zoneOrigin(index), world.pads[zone.id].CFrame.Position
				t.expect(pad.X == origin[1] and pad.Z == origin[3], `{zone.id} is off its origin`)
				local props = 0
				for _, part in area:GetChildren() do
					if table.find({ "Trunk", "Rock", "Bush" }, part.Name) then
						props += 1
						local p = part.CFrame.Position
						local off = math.max(math.abs(p.X - origin[1]), math.abs(p.Z - origin[3]))
						t.expect(off > World.WILD, `{zone.id} scenery in the wild square`)
					end
				end
				t.expect(props > 0, `{zone.id} has no scenery`)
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

	t.test(
		"a sky and atmosphere per theme: day for a light primary, dusk for a dark one",
		function()
			t.expect(World.preset({ primary = "#ffd8a8" }) == "day", "light theme")
			t.expect(World.preset({ primary = "#1c1f3a" }) == "dusk", "dark theme")
			for _, entry in games do
				local lighting = roblox.Instance.new("DataModel"):GetService("Lighting")
				World.sky(entry.config, MapKit, roblox, lighting, nil)
				local preset = World.SKY[World.preset(entry.config.theme)]
				t.expect(lighting:FindFirstChildOfClass("Sky") ~= nil, `{entry.slug} has no Sky`)
				t.expect(
					lighting:FindFirstChildOfClass("Atmosphere") ~= nil,
					`{entry.slug} no haze`
				)
				t.expect(lighting.ClockTime == preset.clock, `{entry.slug} clock`)
			end
		end
	)
end
