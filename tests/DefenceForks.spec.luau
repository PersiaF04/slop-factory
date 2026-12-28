-- Critter Defence forks and targeting (#1756 D1).
local Defence = require("../templates/simulator/src/shared/Defence")
local F = require("../templates/simulator/src/shared/DefenceForks")

return function(t)
	t.test("every species has two forks that reshape a copy of its table", function()
		for id, base in Defence.TOWERS do
			local names = 0
			for fork in F.FORKS[id] do
				names += 1
				t.expect(F.TEXT[fork] and #F.TEXT[fork] == 2, `{fork} has a name and a blurb`)
				local out = F.tower(base, id, fork)
				t.expect(
					out ~= base and out.fork == fork and out.kind == base.kind,
					`{id}.{fork} keeps its kind`
				)
				t.expect(
					out.dps ~= base.dps or out.range ~= base.range,
					`{id}.{fork} changes a number`
				)
			end
			t.expect(names == 2, `{id} has two forks`)
			t.expect(
				F.tower(base, id, nil) == base and F.tower(base, id, "nope") == base,
				"no fork is the base"
			)
		end
		local needle = F.tower(Defence.TOWERS.gale_moth, "gale_moth", "needle")
		t.expect(
			needle.dps == Defence.TOWERS.gale_moth.dps * 2.2 and needle.shred == 2,
			"needle shreds"
		)
		t.expect(Defence.TOWERS.gale_moth.shred == nil, "the base table is untouched")
	end)

	t.test("the fork opens at level 3 once Warden allows it, and only once", function()
		t.expect(not F.open(2, nil, 5) and F.open(3, nil, 2), "level and Warden")
		t.expect(not F.open(3, nil, 1) and not F.open(4, "far", 5), "Warden gate; already forked")
	end)

	t.test(
		"targeting modes pick First, Strongest or Closest, skipping what it can't see",
		function()
			local a = { hp = 10, dist = 9, at = 5 } -- nearest the Anchor
			local b = { hp = 40, dist = 6, at = 20 } -- toughest
			local c = { hp = 10, dist = 2, at = 30 } -- by the pad
			local g = { hp = 99, dist = 1, at = 1, flying = true }
			local pack = { b, g, c, a }
			local function sees(e)
				return not e.flying
			end
			local function left(e)
				return e.at
			end
			t.expect(F.pick("first", pack, sees, left) == a, "first")
			t.expect(F.pick("strongest", pack, sees, left) == b, "strongest")
			t.expect(F.pick("closest", pack, sees, left) == c, "closest")
			t.expect(F.pick("strongest", { c, a }, sees, left) == a, "ties fall to first")
			t.expect(F.pick("first", { g }, sees, left) == nil, "nothing seen")
			t.expect(
				F.nextMode("first") == "strongest" and F.nextMode("closest") == "first",
				"the chip cycles"
			)
			t.expect(F.refund(100) == 70, "a sale refunds 70%")
		end
	)
end
