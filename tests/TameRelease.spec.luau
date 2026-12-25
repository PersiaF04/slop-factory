local Config = require("../templates/tame/src/shared/Config")
local Goals = require("../templates/tame/src/shared/Goals")
local Hooks = require("../templates/tame/src/shared/Hooks")
local Rules = require("../templates/tame/src/shared/Rules")

local MAX_BOND = (Config.bond.maxLevel - 1) * Config.bond.perLevel

return function(t)
	t.test("only a max-level creature can be released, for a blessing and a lure", function()
		local data = Rules.defaults()
		data.roster = {
			c1 = { id = "frost_owl", bond = MAX_BOND - 1 },
			c2 = { id = "star_stag", bond = MAX_BOND },
		}
		t.expect(not Rules.release(Config, data, "c1") and data.roster.c1, "not max level")
		t.expect(not Rules.release(Config, data, "nope"))
		t.expect(Rules.release(Config, data, "c2") and data.roster.c2 == nil)
		t.expect(data.blessings == 1 and data.lures == 1)
		t.expect(not Rules.release(Config, data, "c2"), "released exactly once")
	end)

	t.test("each blessing makes every follower bond 10% faster, online and overnight", function()
		local data = Rules.defaults()
		data.blessings = 3
		data.roster = { c1 = { id = "ember_fox", bond = 0, following = true } }
		t.expect(math.abs(Rules.bondRate(Config, data) - 1.3) < 1e-9)
		Rules.bondTick(Config, data, 10)
		t.expect(math.abs(data.roster.c1.bond - 13) < 1e-9)
		data.lastSeen = 1000
		t.expect(math.abs(Hooks.offlineBond(Config, data, 1100) - 65) < 1e-9)
	end)

	t.test("a release pays back at once and the HUD points at it", function()
		local roster = {}
		for i, creature in Config.collection.collectibles do
			roster[`c{i}`] = { id = creature.id, bond = 0, following = i <= 2 or nil }
		end
		roster.c3.bond = MAX_BOND
		t.expect(Goals.short(Config, roster) == "Release Ember Fox for +10% bond forever")
		t.expect(Rules.outcomeFeel(Config, "released", "ember_fox") == "wow")
		t.expect(
			Rules.outcomeText("released", "Ember Fox")
				== "Ember Fox ran home happy: your followers bond 10% faster forever"
		)
		-- Payback within one session: the rate never drops, since the freed slot is refilled
		-- and blessings only add.
		local data = Rules.defaults()
		t.expect(Rules.bondRate(Config, { blessings = 1 }) > Rules.bondRate(Config, data))
		t.expect(Rules.migrations[2]({}).blessings == 0)
	end)

	t.test("releasing never locks a zone the player had opened", function()
		local data = Rules.defaults()
		data.roster = { c1 = { id = "frost_owl", bond = MAX_BOND } }
		t.expect(Rules.canEnter(Config, data, "ridge"))
		t.expect(Rules.release(Config, data, "c1") and next(data.roster) == nil)
		t.expect(Rules.canEnter(Config, data, "ridge"), "ridge still open after the release")
		t.expect(Rules.zoneBond(Config, data.roster, data.blessings) == MAX_BOND)
		t.expect(Goals.long(Config, {}, 1) == "Tame every creature: 0/5", "the HUD agrees")
		t.expect(Goals.long(Config, {}) == "Bond 0/100 to open Ember Ridge")
	end)

	t.test("blessings stop adding rate at the cap; a release then pays only its lure", function()
		local capped = { blessings = Rules.MAX_BLESSINGS }
		t.expect(Rules.bondRate(Config, { blessings = 99 }) == Rules.bondRate(Config, capped))
		t.expect(math.abs(Rules.bondRate(Config, capped) - 3) < 1e-9, "+200% at most")
		local roster = { c1 = { id = "ember_fox", bond = MAX_BOND, following = true } }
		for i, creature in Config.collection.collectibles do
			roster[`k{i}`] = { id = creature.id, bond = 0 }
		end
		t.expect(
			Goals.short(Config, roster, Rules.MAX_BLESSINGS) == "Release Ember Fox for a free lure"
		)
	end)
end
