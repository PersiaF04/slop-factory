-- The rebirth perks ladder (#976): spec `rebirth.perks` stacking, the next rung and the
-- generated titles every 50 past 100.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Perks = require("../templates/simulator/src/shared/RebirthPerks")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	local kite = luau.load(fs.readFile("games/kite-rush/Config.luau"))()

	t.test("perks stack from the spec ladder", function()
		local none = Perks.forRebirths(kite, 0)
		t.expect(
			none.slots == 0 and none.eggLuck == 0 and not none.autoTrain and not none.cosmic,
			"a fresh player holds nothing"
		)
		local one = Perks.forRebirths(kite, 1)
		t.expect(one.slots == 1, "rebirth 1 unlocks a critter slot")
		local five = Perks.forRebirths(kite, 5)
		t.expect(
			five.autoTrain and five.kiteTrail == false and five.eggLuck == 0.1,
			"rebirth 5 holds auto-train and +10% luck, no trail yet"
		)
		local fifty = Perks.forRebirths(kite, 50)
		t.expect(
			fifty.slots == 2
				and fifty.spins == 1
				and fifty.kiteTrail
				and fifty.goldenBreeze
				and not fifty.cosmic,
			"rebirth 50: 2 slots, +1 spin, trail, Golden Breeze"
		)
		t.expect(Perks.forRebirths(kite, 100).cosmic, "rebirth 100 is Cosmic")
	end)

	t.test("next reports the nearest unearned rung, then the title cadence", function()
		t.expect(Perks.next(kite, 0).at == 1 and Perks.next(kite, 0).perk == "critterSlot")
		t.expect(Perks.next(kite, 1).at == 3 and Perks.next(kite, 1).perk == "autoTrain")
		t.expect(Perks.next(kite, 99).at == 100 and Perks.next(kite, 99).perk == "cosmicRebirth")
		-- Past the listed ladder the generated titles take over every 50.
		local after = Perks.next(kite, 100)
		t.expect(after.at == 150 and after.perk == "title", "title at 150")
		after = Perks.next(kite, 160)
		t.expect(after.at == 200 and after.perk == "title", "title at 200")
	end)

	t.test("a spec without perks climbs no rungs", function()
		local bare = { rebirth = { baseCost = 1, growth = 1, bonusPerRebirth = 0 } }
		t.expect(Perks.next(bare, 200) == nil, "no ladder, no next")
		t.expect(Perks.forRebirths(bare, 99).slots == 0, "nothing held")
	end)

	t.test("early titles: the spec ladder below 100 is sticky (#888)", function()
		local rungs = {
			{ 1, "Breeze Rookie" },
			{ 5, "Gust Cadet" },
			{ 10, "Zephyr Adept" },
			{ 25, "Gale Glider" },
			{ 50, "Tempest Tamer" },
			{ 75, "Sky God" },
		}
		t.expect(Perks.title(kite, 0) == nil, "below the first rung earns nothing")
		for _, rung in rungs do
			t.expect(Perks.title(kite, rung[1]) == rung[2], `rebirth {rung[1]} is {rung[2]}`)
		end
		t.expect(Perks.title(kite, 7) == "Gust Cadet", "between rungs the last earned holds")
		t.expect(Perks.title(kite, 99) == "Sky God", "the ladder tops out before 100")
		local bare = { rebirth = { perks = { { at = 1, perk = "critterSlot" } } } }
		t.expect(Perks.title(bare, 50) == nil, "a ladder without title rungs earns none")
	end)

	t.test("titles: Cosmic Rebirth at 100, the silly list cycles every 50", function()
		t.expect(Perks.title(kite, 100) == "Cosmic Rebirth")
		t.expect(Perks.title(kite, 120) == "Cosmic Rebirth", "sticky between milestones")
		t.expect(Perks.title(kite, 199) == Perks.title(kite, 150), "sticky to the last milestone")
		local titles = Perks.TITLES
		for i, expected in titles do
			t.expect(
				Perks.title(kite, 50 * (i + 2)) == expected,
				`rebirth {50 * (i + 2)} is {expected}`
			)
		end
		t.expect(Perks.title(kite, 50 * (#titles + 3)) == titles[1], "the list cycles")
	end)

	t.test("the server stamps RebirthTitle from the spec-aware title", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			string.find(server, 'SetAttribute%(%s*"RebirthTitle",%s*RebirthPerks%.title%(Config')
				~= nil,
			"the per-second loop re-stamps, so a mid-session rebirth updates the title"
		)
	end)

	t.test("perkLine labels every spec rung for the card ladder", function()
		for _, rung in kite.rebirth.perks do
			local line = Rules.perkLine(rung)
			t.expect(#line > 0 and line ~= rung.perk, `{rung.perk} has a real label`)
		end
		t.expect(Rules.perkLine({ perk = "critterSlot", at = 1 }) == "+1 critter slot")
		t.expect(Rules.perkLine({ perk = "critterSlot", at = 9, amount = 2 }) == "+2 critter slots")
		t.expect(Rules.perkLine({ perk = "eggLuck", at = 5, amount = 0.1 }) == "+10% hatch luck")
		t.expect(Rules.perkLine({ perk = "title", at = 150 }) == "A new title")
		t.expect(
			Rules.perkLine({ perk = "title", at = 75, name = "Sky God" }) == "Sky God",
			"a spec title rung shows its name"
		)
		t.expect(Rules.perkLine({ perk = "unknown", at = 1 }) == "unknown", "fallback is the id")
	end)
end
