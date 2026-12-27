-- Landmarks (#1168): windmills and kite-shop stalls on open grass, clear of the standing
-- scenery, of each other and of bridge headings; seeded, and they fit on the Kite Rush hub.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local Landmarks = require("../templates/simulator/src/server/Landmarks")

local DISC = { { x = 0, z = 0, top = 50, radius = 200 } }

return function(t)
	t.test("pieces are seeded, in the outer band, apart and off bridges and scenery", function()
		local blocked = { { x = 0, z = 140, ex = 30, ez = 30 } } -- a lookout tower south
		local others = { { x = 900, z = 0 } } -- a bridge heads east
		local kinds = Landmarks.HUB
		local a = Landmarks.plan(DISC, IslandDress.reach, blocked, others, MapKit.random(3), kinds)
		local b = Landmarks.plan(DISC, IslandDress.reach, blocked, others, MapKit.random(3), kinds)
		t.expect(#a == #kinds, `{#a} of {#kinds} placed`)
		t.expect(a[2].x == b[2].x and a[2].kind == "Stall", "same seed, same village")
		for i, p in a do
			local out = math.sqrt(p.x * p.x + p.z * p.z) / 200
			t.expect(out >= Landmarks.BAND[1] - 1e-9 and out <= Landmarks.BAND[2] + 1e-9, "band")
			t.expect(p.y == 50, "on the grass")
			local clear = Landmarks.CLEAR[p.kind]
			t.expect(math.abs(p.x) >= 30 + clear or math.abs(p.z - 140) >= 30 + clear, "scenery")
			t.expect(math.abs(math.atan2(p.z, p.x)) > math.rad(Landmarks.LANE), "bridge")
			for j = i + 1, #a do
				local d = math.sqrt((a[j].x - p.x) ^ 2 + (a[j].z - p.z) ^ 2)
				t.expect(d >= Landmarks.APART, "apart")
			end
		end
	end)

	t.test("a crowded island leaves a piece out rather than overlapping", function()
		local everywhere = { { x = 0, z = 0, ex = 400, ez = 400 } }
		local pieces = Landmarks.plan(
			DISC,
			IslandDress.reach,
			everywhere,
			{},
			MapKit.random(1),
			{ "Windmill" }
		)
		t.expect(#pieces == 0, "nowhere free, nothing placed")
	end)

	t.test("the Kite Rush hub fits its six pieces clear of what already stands there", function()
		local file = fs.readFile("games/kite-rush/map/KiteRushMap.rbxm")
		local zones = roblox.deserializeModel(file)[1].Zones
		local hub = zones["1_Meadow_Hub"]
		local discs = IslandDress.discs(hub)
		local blocked = Landmarks.blocked(hub, discs[1].top)
		t.expect(#blocked > 100, `the hub's stations, stalls and paths: {#blocked} boxes`)
		local others = {}
		for _, island in zones:GetChildren() do
			local d = island ~= hub and IslandDress.discs(island)[1]
			if d then
				table.insert(others, { x = d.x, z = d.z })
			end
		end
		local random = MapKit.random(MapKit.seed("kite-rush/1_Meadow_Hub"))
		local pieces =
			Landmarks.plan(discs, IslandDress.reach, blocked, others, random, Landmarks.HUB)
		t.expect(#pieces == #Landmarks.HUB, `{#pieces} of {#Landmarks.HUB} placed`)
	end)

	t.test("the map's islands each get a windmill whose two sails turn crossed", function()
		local file = fs.readFile("games/kite-rush/map/KiteRushMap.rbxm")
		local zones = roblox.deserializeModel(file)[1].Zones
		IslandDress.dress(zones, roblox, MapKit, "kite-rush")
		for _, island in zones:GetChildren() do
			local kinds = { Windmill = 0, Stall = 0 }
			for _, piece in island.Dress.Landmarks:GetChildren() do
				local kind = string.match(piece.Name, "^(%a+)_%d+$")
				kinds[kind] += 1
				if kind == "Windmill" then
					local a, b = piece:FindFirstChild("Sail"), nil
					for _, sail in piece:GetChildren() do
						b = if sail.Name == "Sail" and sail ~= a then sail else b
					end
					t.expect(a:HasTag("Spin") and b:HasTag("Spin"), "the sails spin")
					t.expect(a:GetAttribute("phase") == b:GetAttribute("phase"), "in step")
					local across = a.CFrame.RightVector:Dot(b.CFrame.RightVector)
					local axle = a.CFrame.UpVector:Dot(b.CFrame.UpVector)
					t.expect(math.abs(across) < 1e-3 and axle > 0.999, "crossed on one axle")
				else
					local kites, pennants = 0, 0
					for _, kite in piece:GetChildren() do
						local sways = kite:HasTag("Sway")
						kites += if sways and kite.Name == "Kite" then 1 else 0
						pennants += if sways and kite.Name == "Pennant" then 1 else 0
					end
					t.expect(kites == #Landmarks.KITES, "kites sway on the stall")
					t.expect(pennants == Landmarks.PENNANTS * 2, "both bunting strings sway")
				end
			end
			local hub = island.Name == "1_Meadow_Hub"
			t.expect(kinds.Windmill == (if hub then 3 else 1), `{island.Name} windmills`)
			t.expect(kinds.Stall == (if hub then 3 else 0), `{island.Name} stalls`)
		end
	end)
end
