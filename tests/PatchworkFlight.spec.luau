-- Patchwork Sky quest hooks (#981): glides between chunks and beacon chains, per player.
local roblox = require("@lune/roblox")
local Flight = require("../templates/simulator/src/server/PatchworkFlight")

return function(t)
	t.test("a glide to a different chunk or island counts once per debounce", function()
		local s = Flight.new()
		t.expect(not Flight.step(s, true, "A", 0), "standing on A")
		t.expect(not Flight.step(s, false, nil, 1), "airborne")
		t.expect(Flight.step(s, true, "B", 2), "landed on B: a hop")
		t.expect(not Flight.step(s, true, "B", 3), "standing still isn't a hop")
		Flight.step(s, false, nil, 3)
		t.expect(not Flight.step(s, true, "A", 4), "debounced")
		Flight.step(s, false, nil, 8)
		t.expect(Flight.step(s, true, "B", 9), "counts again after the debounce")
		Flight.step(s, false, nil, 20)
		t.expect(not Flight.step(s, true, "B", 21), "back where it took off")
	end)

	t.test("a seam keeps the take-off place, walking never hops", function()
		local s = Flight.new()
		Flight.step(s, true, "A", 0)
		Flight.step(s, true, nil, 1) -- walked onto a seam
		t.expect(not Flight.step(s, true, "B", 2), "walked to B along the seam")
		Flight.step(s, true, nil, 3)
		Flight.step(s, false, nil, 4)
		t.expect(Flight.step(s, true, "A", 5), "jumped off the seam onto A")
		local fresh = Flight.new()
		Flight.step(fresh, false, nil, 0)
		t.expect(not Flight.step(fresh, true, "A", 1), "no take-off place yet")
	end)

	t.test("beacons chain while airborne and the chain resets on landing", function()
		local s = Flight.new()
		Flight.step(s, true, "A", 0)
		t.expect(not Flight.beacon(s, "b1", true), "touched from the ground")
		Flight.step(s, false, nil, 1)
		t.expect(Flight.beacon(s, "b1", false), "first beacon in the air")
		t.expect(not Flight.beacon(s, "b1", false), "the same beacon twice")
		t.expect(Flight.beacon(s, "b2", false) and Flight.beacon(s, "b3", false), "chained")
		t.expect(Flight.beacon(s, "b1", false) and s.chain == 4, "four without landing")
		Flight.step(s, true, nil, 2) -- landed on a seam: any ground resets
		t.expect(s.chain == 0 and s.last == nil, "chain reset")
		t.expect(not Flight.beacon(s, "b2", true), "grounded touch after landing")
		Flight.step(s, false, nil, 3)
		t.expect(Flight.beacon(s, "b1", false) and s.chain == 1, "a new chain")
	end)

	t.test("the ground underfoot is its chunk, or the island whose roots hold it", function()
		local function part(parent: any): any
			local p = roblox.Instance.new("Part")
			p.Parent = parent
			return p
		end
		local chunk = roblox.Instance.new("Model")
		chunk:AddTag("PatchworkChunk")
		local spawn, cliff, ground =
			roblox.Instance.new("Model"), roblox.Instance.new("Model"), part(nil)
		local models = { ["1_Hub"] = { spawn, cliff } }
		t.expect(Flight.place(part(chunk), models) == chunk, "a chunk's patch")
		t.expect(Flight.place(part(cliff), models) == models["1_Hub"], "any of the hub's roots")
		t.expect(
			Flight.place(part(spawn), models) == Flight.place(part(cliff), models),
			"one island"
		)
		t.expect(Flight.place(ground, models) == nil, "elsewhere is no place")
	end)
end
