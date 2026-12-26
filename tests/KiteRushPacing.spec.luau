-- Kite Rush's long progression (#793), checked by the economy sim over two weeks of regular play
-- (tools/sim/rules.json: two 30-minute sessions a day). A new player reaches Storm Peak (zone 3)
-- in about an hour, Sunset Reef (zone 5) within the first three play days, and Starfall Summit
-- (zone 8) in about two weeks, with no dead zone (no 5-minute wait with nothing to buy) on the way.
local fs = require("@lune/fs")
local Rules = require("../templates/simulator/src/shared/Rules")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/kite-rush/spec.yaml")
local HOUR = 3600

-- When each zone may open, in seconds of play: { earliest, latest }.
local WINDOWS = {
	peak = { 0.5 * HOUR, 1.25 * HOUR },
	reef = { 1.5 * HOUR, 3 * HOUR },
	starfall = { 11 * HOUR, 14 * HOUR },
}

return function(t)
	local report, breaks = Sim.spec(TEXT, 14)
	local opened = {}
	for _, row in Sim.zones(report) do
		opened[row.zone] = row.at
	end

	t.test("kite-rush: two weeks of play keep the curve rules", function()
		t.expect(#breaks == 0, table.concat(breaks, "; "))
	end)

	t.test("kite-rush: zones 3, 5 and 8 open on the pacing targets", function()
		for zone, window in WINDOWS do
			local at = opened[zone]
			local text = if at then `{math.floor(at / 60)} min` else "never"
			t.expect(at and at >= window[1] and at <= window[2], `{zone} opened at {text}`)
		end
	end)

	t.test("kite-rush: 8 zones, each with its own egg of 3-4 pets and every egg hatched", function()
		local spec = Spec.parse(TEXT, "simulator")
		t.expect(#spec.zones == 8, "8 zones")
		local hatched = {}
		for _, unlock in report.unlocks do
			hatched[unlock.goal] = true
		end
		for index, zone in spec.zones do
			t.expect(opened[zone.id] or index == 1, `{zone.id} opens in the run`)
			local egg = Rules.eggFor(spec, zone.id)
			t.expect(egg.id == zone.id and hatched[egg.name], `{zone.id} sells a hatched egg`)
			local pool = Rules.eggPool(spec, zone.id)
			t.expect(#pool.collectibles >= 3 and #pool.collectibles <= 4, `{zone.id}: 3-4 pets`)
			local mythic = pool.rarities[#pool.rarities].name == "Mythic"
			t.expect(mythic == (index >= 5), `{zone.id}: a Mythic from zone 5 up`)
			t.expect((zone.rebirths or 0) > 0 == (index >= 6), `{zone.id}: zones 6+ need rebirths`)
		end
	end)
end
