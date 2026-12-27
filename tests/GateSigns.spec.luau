-- Signposts at the hub's junctions (#1193): one beside each path where it leaves the plaza,
-- off the path and the scenery, its paper boards aimed at the nearest gates and labelled with
-- their spec names on both faces; on the real Kite Rush hub, every path gets one.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Config = require("../games/kite-rush/Config")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local GateWorld = require("../templates/simulator/src/server/GateWorld")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")

return function(t)
	t.test("a post stands beside its lane, its boards at the nearest gates first", function()
		local spots = { { zone = "a", x = 0, z = 100, angle = math.pi / 2 } }
		table.insert(spots, { zone = "b", x = 100, z = 0, angle = 0 })
		table.insert(spots, { zone = "c", x = -100, z = 0, angle = math.pi })
		table.insert(spots, { zone = "d", x = 71, z = 71, angle = math.pi / 4 })
		local P = ZoneGates.POST
		local post = ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, {})[1]
		t.expect(post.x == 100 * P.at[1] and post.z == P.sides[1], "beside the lane, off it")
		t.expect(#post.boards == P.boards and post.boards[1].zone == "b", "nearest first")
		t.expect(post.boards[2].zone == "d" and post.boards[3].zone == "a")
		local b = post.boards[1]
		t.expect(math.abs(b.angle - math.atan2(-post.z, 100 - post.x)) < 1e-9, "aimed at b")
		local wall = { { x = 70, z = 9, ex = 2, ez = 2 } } -- scenery on that side: the other side
		local other = ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, wall)[1]
		t.expect(other.z == -P.sides[1], "the other side")
		local wide = { { x = 70, z = 0, ex = 40, ez = 10 } } -- a wide path's planks: step out
		t.expect(ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, wide)[1].z == P.sides[2])
		local walled = { { x = 70, z = 0, ex = 40, ez = 40 } }
		t.expect(#ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, walled) == 0, "left out")
		t.expect(#ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, {}, {}) == 0, "no gates: none")
	end)

	t.test("every path on the Kite Rush hub gets a labelled, anchored signpost", function()
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		local also = { { x = 500, z = 500 } } -- the arcade plaza's bridge
		IslandDress.dress(map.Zones, roblox, MapKit, "kite-rush", also)
		GateWorld.start(map, Config, roblox, also)
		local hub = map.Zones["1_Meadow_Hub"]
		local paths, planks = 1, {} -- the arcade bridge's lane, then each WindingPath's
		for _, m in hub:GetDescendants() do
			if m:IsA("Model") and m.Name == "WindingPath" then
				paths += 1
				for _, plank in m:GetDescendants() do
					table.insert(planks, plank:IsA("BasePart") and plank or nil)
				end
			end
		end
		local posts = hub.Signposts:GetChildren()
		t.expect(#posts == paths, `{#posts} posts for {paths} paths`)
		local names = {}
		for _, zone in Config.zones do
			names[zone.id] = zone.name
		end
		for _, sign in posts do
			t.expect(sign.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)
			for _, plank in planks do -- the post, in the plank's own frame, stands clear of it
				local at = plank.CFrame:PointToObjectSpace(sign.Post.CFrame.Position)
				local half = plank.Size / 2 + roblox.Vector3.new(1, 0, 1) * sign.Post.Size.X / 2
				t.expect(math.abs(at.X) > half.X or math.abs(at.Z) > half.Z, "off the path")
			end
			for _, p in sign:GetChildren() do
				t.expect(p.Anchored and not p.CastShadow, `{p.Name} anchored, no shadow`)
				if p.Name == "Board" then
					local zone = p:GetAttribute("Zone")
					local gate = hub.ZoneGates[zone].Step.CFrame.Position
					local to = (gate - p.CFrame.Position) * roblox.Vector3.new(1, 0, 1)
					t.expect(p.CFrame.RightVector:Dot(to.Unit) > 0.95, `{zone}'s board aims at it`)
					local guis = p:GetChildren()
					t.expect(#guis == 2 and guis[1].TextLabel.Text == names[zone], "both faces")
				end
			end
		end
	end)
end
