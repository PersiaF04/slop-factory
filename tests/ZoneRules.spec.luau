-- Generated zones in the rules (#1756): Rules.zone knows them, they open one by one after the
-- spec's last zone into data.reach (save v9), train at their own bonus, sell their biome's egg
-- and show their huge prices in e-notation past the suffixes.
local Economy = require("../packages/framework/src/Economy")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")

local LAST = #Config.zones

local function finished(): any -- a save that owns every spec zone, with rebirths to spare
	local data = Rules.defaults(Config)
	for _, zone in Config.zones do
		data.zones[zone.id] = true
	end
	data.rebirths = 5000
	return data
end

return function(t)
	t.test("zone rules: generated zones are zones, owned up to the save's reach", function()
		local id = ZoneGen.id(LAST + 3)
		t.expect(Rules.zone(Config, id).name == (ZoneGen.zone(Config, LAST + 3) :: any).name)
		t.expect(Rules.zone(Config, ZoneGen.id(ZoneGen.MAX + 1)) == nil, "past MAX")
		local data = finished()
		t.expect(not Rules.isUnlocked(Config, data, ZoneGen.id(LAST + 1)), "none bought yet")
		data.reach = LAST + 3
		t.expect(Rules.isUnlocked(Config, data, id) and Rules.isUnlocked(Config, data, "final"))
		t.expect(not Rules.isUnlocked(Config, data, ZoneGen.id(LAST + 4)), "past reach")
		t.expect(Rules.farthest(Config, data) == LAST + 3 and Rules.bestZone(Config, data) == id)
		t.expect(Rules.farthest(Config, Rules.defaults(Config)) == 1, "a new save")
	end)

	t.test("zone rules: generated zones open in order, after the spec, for their price", function()
		local economy, data = Economy.new(Config.currencies), finished()
		data.zones.final = nil
		local first, second = ZoneGen.id(LAST + 1), ZoneGen.id(LAST + 2)
		data.currencies.Breeze = math.huge / 2 -- rich: only the order and gates refuse
		t.expect(not Rules.unlockZone(Config, economy, "p", data, first), "the spec's last first")
		data.zones.final = true
		t.expect(not Rules.unlockZone(Config, economy, "p", data, second), "one by one")
		data.rebirths = 0
		t.expect(not Rules.unlockZone(Config, economy, "p", data, first), "rebirth gated")
		data.rebirths = 5000
		local cost = (ZoneGen.zone(Config, LAST + 1) :: any).cost
		data.currencies.Breeze = cost * 2
		t.expect(Rules.unlockZone(Config, economy, "p", data, first), "bought")
		t.expect(data.reach == LAST + 1 and data.currencies.Breeze == cost, "reach moved, paid")
		t.expect(not Rules.unlockZone(Config, economy, "p", data, first), "already owned")
		t.expect(not Rules.unlockZone(Config, economy, "p", data, second), "too expensive")
	end)

	t.test("zone rules: a generated zone trains at its bonus and sells its biome's egg", function()
		local zone = ZoneGen.zone(Config, LAST + 2) :: any
		local gain = Rules.trainGain(Config, zone.id, 1)
		t.expect(gain == math.floor(Config.train.base * (1 + zone.bonus)), `gain {gain}`)
		t.expect(gain > Rules.trainGain(Config, "final", 1), "more than the last spec zone")
		t.expect(Rules.eggFor(Config, zone.id).id == zone.biome, "the biome's egg")
	end)

	t.test("zone rules: prices past the suffixes read in e-notation", function()
		t.expect(Rules.abbreviate(3.3e33) == "3.3Dc" and Rules.abbreviate(9.9e35) == "990.0Dc")
		t.expect(Rules.abbreviate(1.25e45) == "1.2e45" and Rules.abbreviate(1e300) == "1.0e300")
		t.expect(Rules.times(6.6e34 + 1) == "66.0Dc")
	end)

	t.test("zone rules: v8 saves migrate to v9 with no generated zone and nothing lost", function()
		local schema = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		})
		t.expect(Config.saveVersion >= 9 and schema:fresh().reach == 0, "fresh")
		local data = schema:load({ _version = 8, rebirths = 2, zones = { cliffs = true } }) :: any
		t.expect(
			data._version == Config.saveVersion and data.reach == 0 and data.rebirths == 2,
			"migrated"
		)
		t.expect(data.zones.cliffs and Rules.farthest(Config, data) == 2, "zones kept")
	end)
end
