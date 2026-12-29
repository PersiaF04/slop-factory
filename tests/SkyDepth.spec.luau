-- Sky depth (#1168): seeded rings of far islands beyond the map and drifting clouds inside the
-- Animator's bounds, all in Workspace.SkyDepth, and the map's far models kept in view.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local SkyDepth = require("../templates/simulator/src/server/SkyDepth")

local function map(): any
	local shipped = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
	for _, group in { shipped.Zones, shipped.Sky.HorizonIslands } do
		for _, model in group:GetChildren() do
			model.WorldPivot = model.WorldPivotData -- Lune reads the saved pivot by this name
		end
	end
	return shipped
end

return function(t)
	t.test("the plan is seeded, a near ring and a far one, clouds in the drift box", function()
		local a = SkyDepth.plan({ x = 0, z = 300 }, MapKit.random(5))
		local b = SkyDepth.plan({ x = 0, z = 300 }, MapKit.random(5))
		t.expect(a.islands[3].x == b.islands[3].x, "same seed, same sky")
		t.expect(#a.islands == 14 and #a.clouds == SkyDepth.CLOUDS, "6 + 8 islands")
		for _, island in a.islands do
			local out = math.sqrt(island.x ^ 2 + (island.z - 300) ^ 2)
			local layer = SkyDepth.LAYERS[island.layer]
			t.expect(out >= layer.out[1] - 1 and out <= layer.out[2] + 1, "in its ring")
		end
		for _, cloud in a.clouds do
			-- the Kite Rush client's Animator bounds (games/kite-rush/client/Ambience)
			local inside = math.abs(cloud.x) < 4000 and cloud.y > -200 and cloud.y < 1200
			t.expect(
				inside and cloud.z > -3000 and cloud.z < 4500,
				"drifts without wrapping at once"
			)
		end
	end)

	t.test("built as Workspace.SkyDepth: far islands stay in view, clouds drift through", function()
		local world = roblox.Instance.new("Folder")
		local root =
			SkyDepth.build(SkyDepth.plan({ x = 0, z = 0 }, MapKit.random(9)), roblox, world)
		t.expect(world:FindFirstChild("SkyDepth") == root, "a named tree")
		local parts = 0
		for _, island in root.FarIslands:GetChildren() do
			t.expect(island.ModelStreamingMode.Name == "Persistent", "far islands stay in view")
			parts += #island:GetChildren()
		end
		for _, puff in root.Clouds:GetChildren() do
			t.expect(puff:HasTag("DriftCloud") and not puff.CanCollide, "clouds drift through")
			parts += 1
		end
		t.expect(parts <= 140, `{parts} parts, budget 140`)
	end)

	t.test(
		"on the Kite Rush map: a named tree, clear of the horizon, far models in view",
		function()
			local shipped, world = map(), roblox.Instance.new("Folder")
			local root = SkyDepth.dress(shipped, roblox, MapKit, "kite-rush", world)
			t.expect(world:FindFirstChild("SkyDepth") == root, "Workspace.SkyDepth")
			local lod = shipped.Zones["1_Meadow_Hub"].LevelOfDetail.Name
			t.expect(lod ~= "Automatic", `islands ask for a far stand-in: {lod}`)
			t.expect(
				shipped.Zones["1_Meadow_Hub"].ModelStreamingMode.Name == "Atomic",
				"a far island streams in whole (#1569)"
			)
			local parts = 0
			for _, island in root.FarIslands:GetChildren() do
				t.expect(island.ModelStreamingMode.Name == "Persistent", "far islands stay in view")
				for _, horizon in shipped.Sky.HorizonIslands:GetChildren() do
					local gap = (island.Grass.CFrame.Position - horizon.WorldPivot.Position).Magnitude
					t.expect(gap > 500, `{island.Name} keeps 500 studs from {horizon.Name}: {gap}`)
				end
				parts += #island:GetChildren()
			end
			for _, puff in root.Clouds:GetChildren() do
				t.expect(puff:HasTag("DriftCloud") and not puff.CanCollide, "clouds drift through")
				parts += 1
			end
			t.expect(parts <= 140, `{parts} parts, budget 140`)
			for _, horizon in shipped.Sky.HorizonIslands:GetChildren() do
				t.expect(horizon.ModelStreamingMode.Name == "Persistent", "the map's horizon too")
			end
		end
	)
end
