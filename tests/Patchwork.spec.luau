-- The Patchwork Sky plan (#981): deterministic, bounded, restorable, and nothing without an event.
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local Config = require("../games/kite-rush/Config")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local v, cf = roblox.Vector3.new, roblox.CFrame.new
local spec: any = Config

local function island(id: number, at: any, radius: number, anchor: any)
	return { id = id, pivot = cf(at), centre = at, radius = radius, anchor = anchor }
end
local ISLANDS = { -- out of order on purpose
	island(2, v(800, 150, -200), 600, v(833, 150, -231)),
	island(1, v(0, 100, 300), 390, v(0, 100, 300)),
	island(3, v(2400, 235, 150), 120, v(2168, 235, 72)),
}
local BY_ID = {}
for _, island in ISLANDS do
	BY_ID[island.id] = island
end
local ENDS = { { island = 1, at = v(308, 101, 138), toward = v(-1, 0, 0) } }

local function plan(config: any, on: boolean): any
	return Patchwork.plan(roblox, config, on, ISLANDS, ENDS)
end

return function(t)
	t.test("the Dev place always transforms; no event or an off event changes nothing", function()
		local on = Rules.event(Config, 0, spec.publish.devPlaceId)
		t.expect(on and plan(Config, on) ~= nil, "on in Dev")
		t.expect(plan(Config, false) == nil, "off: no plan")
		local plain = table.clone(spec)
		plain.event = nil
		t.expect(plan(plain, true) == nil, "no event block: no plan")
	end)
	t.test("the plan is deterministic and keeps every original pivot", function()
		local a, b = plan(Config, true), plan(Config, true)
		t.expect(#a.islands == 3 and a.islands[1].id == 1, "every island, in id order")
		for i, island in a.islands do
			t.expect(island.to == b.islands[i].to, "same seed, same move")
			local source = BY_ID[island.id]
			t.expect(island.from == source.pivot, "the original pivot is kept for the restore")
		end
	end)
	t.test(
		"each island tilts at most 10 degrees (less on wide ones) and lifts at most 20",
		function()
			for _, island in plan(Config, true).islands do
				local source = BY_ID[island.id]
				local up = island.move:VectorToWorldSpace(v(0, 1, 0))
				local tilt = math.deg(math.acos(math.clamp(up.Y, -1, 1)))
				t.expect(tilt <= 10 + 1e-6, `island {island.id} tilts {tilt}`)
				t.expect(
					math.rad(tilt) * source.radius <= Patchwork.EDGE + 1,
					"the rim moves at most EDGE"
				)
				local lift = (island.move * source.centre).Y - source.centre.Y
				t.expect(math.abs(lift) <= Patchwork.LIFT + 1e-6, `lift {lift}`)
			end
		end
	)
	t.test("seam ramps bridge each gap and stay walkable", function()
		local p = plan(Config, true)
		t.expect(#p.ramps == 1, "the hub end of route 1-2 moved")
		for _, r in p.ramps do
			local slope = math.asin(math.abs(r.cf.LookVector.Y))
			t.expect(slope <= Patchwork.SLOPE + 1e-6, "walkable")
		end
		local flat = Patchwork.ramp(roblox, roblox.CFrame.new(), v(0, 0, 0), v(1, 0, 0))
		t.expect(flat == nil, "no gap, no ramp")
		local up = Patchwork.ramp(roblox, cf(0, 10, 0), v(0, 0, 0), v(1, 0, 0)) :: any
		t.expect(up and up.cf.LookVector.Y > 0 and up.cf.Position.X < 0, "rises from the bridge")
	end)
	t.test("neon stitches zigzag high between neighbouring islands", function()
		local p = plan(Config, true)
		t.expect(#p.stitches >= 4, "stitches along 1-2 and 2-3")
		for _, s in p.stitches do
			t.expect(
				s.length > 0 and s.cf.Position.Y > 100 + Patchwork.STITCH.height - 30,
				"high up"
			)
		end
		local zig = Patchwork.stitches(roblox, v(0, 0, 0), v(400, 0, 0))
		local function tip(k: number): number -- each stitch's far end, off the line
			return zig[k].cf.Position.Z + zig[k].cf.LookVector.Z * zig[k].length / 2
		end
		t.expect(#zig == 4 and math.abs(tip(1)) > 10, "zigzags off the line")
		t.expect(tip(1) * tip(2) < 0 and math.abs(tip(4)) < 1e-3, "back across it, then home")
	end)
	t.test("the fortress hovers over the hub and 5 chunks spiral down from it", function()
		local p = plan(Config, true)
		t.expect(p.fortress.Position == v(0, 260, 300), "at (0, 260, 300)")
		t.expect(#p.chunks == 5 and p.chunks[1].kind ~= p.chunks[2].kind, "five mismatched chunks")
		local s = Patchwork.SPIRAL
		for k = 2, 5 do
			local a, b = p.chunks[k - 1].cf.Position, p.chunks[k].cf.Position
			local flat = ((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) ^ 0.5
			t.expect(math.abs(a.Y - b.Y - s.drop) < 1e-6 and flat <= 4 * s.drop, "a glide down")
		end
	end)
end
