-- Kite skydiving on the server (#1167): a dive starts only on the jump pad and drops the
-- character, the flare is graded by the server's height, and how a dive settles.
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local KiteDive = require("../templates/simulator/src/server/KiteDive")
local Skydive = require("../templates/simulator/src/shared/Skydive")

local SPEC = {
	from = "peak",
	height = 700,
	drift = 240,
	pad = 12,
	rings = { count = 6, radius = 12 },
	fall = { dive = 80, tuck = 140, glide = 14, steer = 55 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
	pay = { base = 10, ring = 5, miss = 0.25, mult = { perfect = 3, good = 2, late = 1 } },
	cooldown = 15,
	limit = 40,
	board = { size = 5, seconds = 600 },
}
local JUMP, LAND = { x = 2000, y = 235, z = 300 }, { x = 0, y = 100, z = 300 }

local function world()
	local w = { clock = 0, where = {}, sent = {} }
	w.dive = KiteDive.new(SPEC, Skydive, DiveScore, {
		jump = function()
			return JUMP
		end,
		land = function()
			return LAND
		end,
		at = function(player)
			return w.where[player]
		end,
		place = function(player, drop)
			w.where[player] = drop
		end,
		now = function()
			return w.clock
		end,
		seed = function()
			return 7
		end,
		send = function(player, kind, payload)
			table.insert(w.sent, { player, kind, payload })
		end,
	})
	function w.last(kind)
		for i = #w.sent, 1, -1 do
			if w.sent[i][2] == kind then
				return w.sent[i][3]
			end
		end
		return nil
	end
	return w
end

return function(t)
	t.test("a dive starts only beside the jump pad, once, and drops the character", function()
		local w = world()
		w.where.ana = { x = 0, y = 100, z = 0 }
		t.expect(select(2, w.dive.start("ana")) == "not on the jump pad")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("ana") and w.last("start").seed == 7, "started")
		t.expect(w.where.ana.y == 800 and w.where.ana.x == 240, "placed at the drop")
		t.expect(select(2, w.dive.start("ana")) == "already diving")
		t.expect(select(2, w.dive.start("bo")) == "no character")
	end)

	t.test("the flare is graded by the height the server sees, once a dive", function()
		local w = world()
		t.expect(w.dive.flare("ana") == nil, "no dive, no flare")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.dive.start("ana")
		w.where.ana = { x = 0, y = 160, z = 300 }
		t.expect(w.dive.flare("ana") == "perfect" and w.last("flare") == "perfect", "60 up")
		t.expect(w.dive.flare("ana") == nil, "only once")
		w.dive.cancel("ana", "no character")
		t.expect(w.last("end").cancelled == "no character", "a cancel tells the diver")
		t.expect(w.dive.start("ana") == false, "off the jump pad again")
	end)

	t.test("settle: at rest on the pad, beside it, hovering, below, past the limit", function()
		local on, off = { x = 5, y = 103, z = 302 }, { x = 40, y = 103, z = 300 }
		local still = KiteDive.STILL
		t.expect(KiteDive.settle(SPEC, LAND, on, 0.1, 9) == nil, "still moving")
		t.expect(KiteDive.settle(SPEC, LAND, on, still, 9) == "landed", "at rest on it")
		t.expect(KiteDive.settle(SPEC, LAND, off, still, 9) == "out", "at rest beside it")
		local high = { x = 0, y = 400, z = 300 }
		t.expect(KiteDive.settle(SPEC, LAND, high, still, 9) == "out", "hovering is no landing")
		t.expect(KiteDive.settle(SPEC, LAND, { x = 0, y = 80, z = 0 }, 0, 9) == "out", "below")
		t.expect(KiteDive.settle(SPEC, LAND, high, 0, 41) == "out", "past the limit")
	end)
end
