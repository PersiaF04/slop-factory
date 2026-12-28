-- StormView spec (#1830 P3): weak spots ride the contract on the cloud's bounding sphere,
-- each hop pops a sparkle, pools stay capped, taps on the cloud call hit(onSpot) once,
-- and a fight that's off parks everything.
local StormBreaker = require("../templates/simulator/src/shared/StormBreaker")
local Theme = require("../templates/simulator/src/shared/Theme")
local StormView = require("../templates/simulator/src/client/StormView")
local roblox = require("@lune/roblox") :: any
local PLAZA, V3 = roblox.Vector3.new(0, 0, 0), roblox.Vector3.new

local SEED = 77

local function mountView(pops: { any }?)
	local into = roblox.Instance.new("Folder")
	local cloud = roblox.Instance.new("Part")
	cloud.Size, cloud.Position = V3(20, 10, 20), V3(0, 60, 0)
	local hits, taps = {}, nil
	local api = StormView.mount({
		rbx = roblox,
		tokens = Theme.base,
		storm = StormBreaker,
		cloud = cloud,
		plaza = PLAZA,
		into = into,
		seed = SEED,
		hit = function(onSpot)
			table.insert(hits, onSpot)
		end,
		tap = function(_cloud, fn)
			taps = fn
		end,
		juice = {
			pop = function(part, text)
				if pops then
					table.insert(pops, part.Name .. text)
				end
			end,
		},
	})
	return {
		api = api,
		cloud = cloud,
		hits = hits,
		tap = function(p)
			taps(p)
		end,
	}
end

return function(t)
	t.test("spots ride the bounding sphere, hop with a pop and pool stays capped", function()
		local pops = {}
		local v = mountView(pops)
		v.api.step(10, 3, true) -- phase 3 carries all three spots
		local r = v.cloud.Size.Magnitude / 2 * 0.55
		for i, s in StormBreaker.spots(SEED, 3, 10) do
			local want = v.cloud.Position
				+ V3(
						math.cos(s.yaw) * math.cos(s.pitch),
						math.sin(s.pitch),
						math.sin(s.yaw) * math.cos(s.pitch)
					)
					* r
			t.expect((v.api.spots[i].Position - want).Magnitude < 1e-3, `spot{i} off the sphere`)
		end
		v.api.step(10.5, 1, true) -- phase 1: one spot, the rest park
		t.expect(v.api.spots[3].Position == v.api.park, "thinner phase parks the rest")
		v.api.step(10.9, 3, true)
		local before = #pops
		v.api.step(12.1, 3, true) -- a new hop (phase 3 hops every 2 s)
		t.expect(#pops == before + 3, "each hop pops a sparkle: " .. #pops)
		v.api.step(12.5, 1, false)
		t.expect(v.api.spots[1].Position == v.api.park, "off parks the spots")
	end)

	t.test("a tap on the cloud calls hit once, onSpot near a marker", function()
		local v = mountView()
		v.api.step(10, 3, true)
		v.tap(v.api.spots[1].Position + V3(1, 0, 0)) -- inside REACH
		v.tap(PLAZA) -- far from every spot
		t.expect(#v.hits == 2 and v.hits[1] == true and v.hits[2] == false, "near a spot is on it")
		v.api.step(11, 3, false)
		t.expect(v.api.spots[1].Position == v.api.park, "off parks it all")
	end)
end
