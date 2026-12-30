-- Rules.zone/isUnlocked used to rescan config.zones per call, and the sim models call them
-- once per zone per goals/income pass — O(zones) work done O(zones) times. ZoneGen now
-- memoizes the id->number map and the fitted curve per zones table (weak keys), so lookups
-- stay flat as zone lists grow; these specs pin the index's invalidation and that flatness
-- at 500 zones (#1756).
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")

local function configWith(count: number): any
	local zones = table.create(count)
	for n = 1, count do
		zones[n] = { id = `zone{n}`, cost = n * 100, bonus = n, rebirths = n - 1 }
	end
	return { zones = zones }
end

local function clocked(config: any, ids: { string }, data: any, rounds: number): number
	local start = os.clock()
	for _ = 1, rounds do
		for _, id in ids do
			Rules.isUnlocked(config, data, id)
		end
	end
	return os.clock() - start
end

local ROUNDS = 200

return function(t)
	t.test("the zone index follows its table: appends rebuild, copies reindex", function()
		local config = configWith(3)
		t.expect(Rules.zone(config, "zone2").bonus == 2 and Rules.zone(config, "nope") == nil)
		table.insert(config.zones, { id = "zone4", cost = 400, bonus = 4 })
		t.expect(Rules.zone(config, "zone4").bonus == 4, "an appended zone resolves")
		local copy = configWith(3)
		copy.zones[2] = { id = "zone2", cost = 200, bonus = 99 }
		t.expect(Rules.zone(copy, "zone2").bonus == 99, "a rebuilt table gets a fresh index")
	end)

	t.test("spec zone lookups stay flat from 10 to 500 zones", function()
		local small, big = configWith(10), configWith(500)
		local ids = { "zone7", "zone1", "nope" } -- a deep hit, a shallow hit, a full miss
		local data = { zones = { zone7 = true } }
		clocked(small, ids, data, 1) -- build both indexes outside the timing
		clocked(big, ids, data, 1)
		local a, b = clocked(small, ids, data, ROUNDS), clocked(big, ids, data, ROUNDS)
		local ratio = b / math.max(a, 1e-6)
		print(`zone bench: 10 zones {a * 1e3}ms, 500 zones {b * 1e3}ms (x{ratio})`)
		t.expect(ratio < 3, `500-zone lookup ran {ratio}x the 10-zone time, not flat`)
	end)

	t.test("generated zone lookups stay flat from 10 to 500 spec zones", function()
		local small, big = configWith(10), configWith(500)
		local ids = { ZoneGen.id(600), ZoneGen.id(700) } -- both past either spec, under MAX
		local data = { reach = 600 }
		clocked(small, ids, data, 1) -- fit the curves outside the timing
		clocked(big, ids, data, 1)
		local a, b = clocked(small, ids, data, ROUNDS), clocked(big, ids, data, ROUNDS)
		local ratio = b / math.max(a, 1e-6)
		print(`zone bench (generated): 10 zones {a * 1e3}ms, 500 zones {b * 1e3}ms (x{ratio})`)
		t.expect(ratio < 3, `generated lookup at 500 zones ran {ratio}x the 10-zone time`)
	end)
end
