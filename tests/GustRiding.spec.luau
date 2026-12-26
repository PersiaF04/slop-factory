-- Gust Riding (#852): the seeded gust schedule, Perfect Pulls, the combo cap, the anti-macro
-- rejections and the spec's optional `gust` block.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")

local CONFIG = { gust = { every = 30, jitter = 5, window = 1.2 } }

local function loadSpec(gust: any?): (any, { string }?)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	if gust ~= nil then
		spec.gust = gust
	end
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

-- Half a second into gust `k` for this seed.
local function inGust(seed: number, k: number): number
	local start = Rules.nextGust(CONFIG, seed, k * 30 - 10)
	return start + 0.5
end

return function(t)
	t.test("the schedule is the same for a seed and differs between seeds", function()
		local a, b, other = {}, {}, {}
		for k = 1, 50 do
			a[k], b[k] = Rules.nextGust(CONFIG, 42, k * 30), Rules.nextGust(CONFIG, 42, k * 30)
			other[k] = Rules.nextGust(CONFIG, 7, k * 30)
		end
		t.expect(table.concat(a, ",") == table.concat(b, ","), "same seed, same gusts")
		t.expect(table.concat(a, ",") ~= table.concat(other, ","), "another seed shifts them")
	end)

	t.test("each gust lands within its jitter, lasts the window and never overlaps", function()
		local seed, last = 1234567, -math.huge
		for k = 1, 200 do
			local start = Rules.nextGust(CONFIG, seed, k * 30 - 10)
			t.expect(math.abs(start - k * 30) <= 5, `gust {k} within its jitter`)
			local gust = Rules.gustAt(CONFIG, seed, start + 0.01)
			local lasts = gust and gust.ends - gust.start
			t.expect(gust and gust.index == k and math.abs(lasts - 1.2) < 1e-9, `gust {k} window`)
			t.expect(Rules.gustAt(CONFIG, seed, start + 1.2) == nil, "shut at its edge")
			t.expect(start > last + 1.2, "after the previous gust ends")
			last = start
		end
	end)

	t.test("a perfect pull pays x3 and builds to x10; a miss pays x1 and resets", function()
		local seed = 99
		local state = { seed = seed }
		local want = { 3, 4, 5, 6, 7, 8, 9, 10, 10, 10 }
		for k, multiplier in want do
			local result = Rules.pull(CONFIG, state, 1, inGust(seed, k))
			t.expect(result.perfect and result.multiplier == multiplier, `pull {k} x{multiplier}`)
			t.expect(result.combo == k and state.combo == k)
		end
		local clear = inGust(seed, 20) + 10 -- no gust 10 s after one starts
		local miss = Rules.pull(CONFIG, state, 1, clear)
		t.expect(not miss.perfect and miss.multiplier == 1 and miss.combo == 0, "miss resets")
		t.expect(Rules.pull(CONFIG, state, 1, inGust(seed, 21)).multiplier == 3, "builds again")
	end)

	t.test("holds that are too short, too long or too frequent are rejected", function()
		local state = { seed = 5 }
		local result, why = Rules.pull(CONFIG, state, 0.1, 100)
		t.expect(result == nil and why == "short" and state.last == nil, "a tap is not a pull")
		result, why = Rules.pull(CONFIG, state, 60, 100)
		t.expect(result == nil and why == "long", "a held macro")
		t.expect(Rules.pull(CONFIG, state, 1, 100) ~= nil)
		result, why = Rules.pull(CONFIG, state, 0.5, 101)
		t.expect(result == nil and why == "fast" and state.last == 100, "spam keeps no state")
		t.expect(Rules.pull(CONFIG, state, 0.5, 101.5) ~= nil, "after the gap")
	end)

	t.test("a Config without a gust block keeps the defaults", function()
		local spec = Rules.gustSpec({})
		t.expect(spec.every == Rules.GUSTS.every and spec.window == Rules.GUSTS.window)
	end)

	t.test("the spec fills the gust block; overlapping gusts error", function()
		local gust = loadSpec().gust
		t.expect(gust.every == 30 and gust.jitter == 5 and gust.window == 1.2, "kite-rush")
		gust = loadSpec({ every = 12 }).gust
		t.expect(gust.every == 12 and gust.jitter == 5, "missing pieces default")
		local _, errors = loadSpec({ every = 10, jitter = 4, window = 3 })
		t.expect(errors ~= nil and table.concat(errors, ";"):find("gust.every") ~= nil)
	end)
end
