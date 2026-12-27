-- Space islands (#977): the island plan in shared/Space is deterministic — a golden-angle
-- ring around the plaza column — and maps positions back to their island for the client's
-- sky swap and the Moon's low-gravity override.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Space = require("../templates/simulator/src/shared/Space")

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

	t.test("the island plan is deterministic, high and spread out", function()
		local a, b = Space.islands(config), Space.islands(config)
		t.expect(#a > 0, "space zones in the spec")
		t.expect(#a == #b, "same island count every call")
		for i, island in a do
			local again = b[i]
			t.expect(island.x == again.x and island.y == again.y and island.z == again.z)
			t.expect(island.y >= Space.BASE_Y, `{island.zone.id} at y>={Space.BASE_Y}`)
			t.expect(island.zone.space, `{island.zone.id} flagged space`)
			t.expect((island.zone.rebirths or 0) >= 100, `{island.zone.id} gated by rebirths`)
		end
		for i = 1, #a - 1 do
			for j = i + 1, #a do
				local flat = (a[i].x - a[j].x) ^ 2 + (a[i].z - a[j].z) ^ 2
				t.expect(
					flat > 100 * 100 or math.abs(a[i].y - a[j].y) > 200,
					`islands {i} and {j} clear of each other`
				)
			end
		end
	end)

	t.test("Space.at finds the island under a position; isHigh gates the sky swap", function()
		local v3 = roblox.Vector3.new
		local moon
		for _, island in Space.islands(config) do
			if island.zone.lowGravity then
				moon = island
			end
		end
		t.expect(moon ~= nil, "a low-gravity island exists")
		local hit = Space.at(config, v3(moon.x, moon.y + 10, moon.z))
		t.expect(hit ~= nil and hit.id == moon.zone.id, "standing on the Moon finds it")
		t.expect(Space.at(config, v3(0, 0, 0)) == nil, "the plaza is not space")
		t.expect(
			Space.at(config, v3(moon.x, moon.y - 500, moon.z)) == nil,
			"well below an island is not that island"
		)
		t.expect(Space.isHigh(Space.BASE_Y) and not Space.isHigh(300))
	end)

	-- The client swap (#977): starry sky + Moon gravity while up there, all restored below.
	t.test("SpaceSky swaps the sky at height and gravity on the Moon", function()
		local SpaceSky = require("../templates/simulator/src/client/SpaceSky")
		local v3, c3 = roblox.Vector3.new, roblox.Color3.new
		local islands = Space.islands(config)
		local moon = islands[1] -- kite-rush's first space zone is the lowGravity Moon
		local other = islands[2]
		local character = roblox.Instance.new("Model")
		local root = roblox.Instance.new("Part")
		root.Name, root.Parent = "HumanoidRootPart", character
		local lighting =
			{ ClockTime = 14, FogEnd = 1000, FogColor = c3(1, 1, 1), Ambient = c3(0.5, 0.5, 0.5) }
		local skyParent = roblox.Instance.new("Folder")
		local ws = { Gravity = 196.2 }
		local step
		local st = SpaceSky.start({
			config = config,
			space = Space,
			lighting = lighting,
			skyParent = skyParent,
			workspace = ws,
			player = { Character = character },
			rbx = roblox,
			onStep = function(fn)
				step = fn
			end,
		})
		root.Position = v3(0, 5, 0)
		step()
		t.expect(st.space == false and st.sky == nil, "day sky on the ground")
		root.Position = v3(moon.x, moon.y + 10, moon.z)
		step()
		t.expect(st.space == true, "in space on the Moon")
		t.expect(st.sky ~= nil and st.sky.StarCount == SpaceSky.STARS, "starry Sky mounted")
		t.expect(st.sky.Parent == skyParent, "Sky under Lighting")
		t.expect(lighting.ClockTime == 0, "midnight")
		t.expect(ws.Gravity == SpaceSky.LOW_GRAVITY, "Moon gravity")
		root.Position = v3(other.x, other.y + 10, other.z)
		step()
		t.expect(ws.Gravity == 196.2, "normal gravity off the Moon")
		t.expect(st.sky ~= nil, "still starry on another island")
		root.Position = v3(0, 5, 0)
		step()
		t.expect(st.sky == nil and lighting.ClockTime == 14, "day restored below")
		t.expect(ws.Gravity == 196.2, "gravity restored")
	end)

	t.test("SpaceSky eases its swaps and keeps the day look through a bounce", function()
		local SpaceSky = require("../templates/simulator/src/client/SpaceSky")
		local moon = Space.islands(config)[1]
		local character = roblox.Instance.new("Model")
		local root = roblox.Instance.new("Part")
		root.Name, root.Parent = "HumanoidRootPart", character
		local c = roblox.Color3.new(0.5, 0.5, 0.5)
		local lighting = { ClockTime = 14, FogEnd = 1000, FogColor = c, Ambient = c }
		local step, eased = nil, {}
		SpaceSky.start({
			config = config,
			space = Space,
			lighting = lighting,
			skyParent = roblox.Instance.new("Folder"),
			workspace = { Gravity = 196.2 },
			player = { Character = character },
			rbx = roblox,
			onStep = function(fn)
				step = fn
			end,
			set = function(_, goal) -- a tween that never finishes inside the test
				table.insert(eased, goal)
				return { Completed = { Once = function() end } }
			end,
		})
		local up, down =
			roblox.Vector3.new(moon.x, moon.y + 10, moon.z), roblox.Vector3.new(0, 5, 0)
		for _, at in { up, down, up, down } do
			root.Position = at
			step()
		end
		t.expect(#eased == 4 and lighting.ClockTime == 14, "eased, never set at once")
		t.expect(eased[1].ClockTime == 0 and eased[3].ClockTime == 0, "toward midnight")
		t.expect(eased[4].ClockTime == 14 and eased[4].FogEnd == 1000, "the day look kept")
	end)
end
