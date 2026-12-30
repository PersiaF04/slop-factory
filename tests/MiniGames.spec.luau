-- Mini-games (#888): the Storm Piñata / Sky Obby rules and the spec's `minigames` block.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")

-- A spec body good enough to parse: kite-rush's own spec, maybe with a minigames block.
local function loadSpec(minigames: any?): (any, { string }?)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	if minigames ~= nil then
		spec.minigames = minigames
	end
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

return function(t)
	t.test("the spec block defaults a 10-minute piñata and obby", function()
		local config = loadSpec(nil)
		local pinata = config.minigames.pinata
		t.expect(pinata.every == 600 and pinata.window == 60, "a 60s burst every 10 minutes")
		-- #1756: 3x the orbs over 3x the burst area, the pot only 1.5x (3 trains an orb, was 6)
		t.expect(pinata.hits == 150 and pinata.orbs == 30 and pinata.pot == 90, "the default pot")
		t.expect(pinata.players == 10, "the hits baseline: a 10-strong server")
		t.expect(Rules.pinataOrb(config) == 3, "each orb of the wider burst pays 3")
		local obby = config.minigames.obby
		t.expect(
			obby.cooldown == 600 and obby.reward == 120,
			"a 10-minute chest, 3x pay for the 3x climb"
		)
		local gust = config.minigames.gust
		t.expect(
			-- Vast field (#1756): 4x the stars (density held), 2x the window, ~half pay a star.
			gust.every == 600
				and gust.window == 60
				and gust.stars == 120
				and gust.pay == 8,
			"60s of 120 stars every 10 minutes"
		)
		t.expect(
			Rules.CATCH_TEXT.left == "%ds" and Rules.CATCH_TEXT.caught == "%d stars",
			"the catch HUD strings ship too"
		)
		t.expect(
			Rules.PINATA_TEXT.burst:find("%%s") ~= nil and Rules.OBBY.label == "Obby Chest",
			"the HUD strings ship with the tables"
		)
		local race = config.minigames.race
		t.expect(
			race.every == 900 and race.lobby == 20 and race.course == 1500,
			"a 20s lobby every 15 minutes, 1500-stud course"
		)
		t.expect(race.lanes == 3 and race.speed == 40, "3 lanes at 40 studs/s")
		t.expect(race.currency == "Gems" and race.prizes[1] == 25, "Gems podium prizes")
	end)

	t.test("a lobby at least as long as the interval is a spec error", function()
		local _, errors = loadSpec({ race = { every = 20, lobby = 20 } })
		t.expect(
			errors and table.concat(errors, ","):find("race.lobby", 1, true) ~= nil,
			"lobby >= every is flagged"
		)
		_, errors = loadSpec({ race = { currency = "Wind" } })
		t.expect(
			errors and table.concat(errors, ","):find("race.currency", 1, true) ~= nil,
			"a prize outside spec.currencies is flagged"
		)
	end)

	t.test("the lobby opens before each boundary and pays in finishing order", function()
		local config = { minigames = { race = { every = 900, lobby = 20 } } }
		local open, left = Rules.race(config, 900 * 4 - 10)
		t.expect(open and left == 10, "10s before the boundary the lobby is open")
		open, left = Rules.race(config, 900 * 4 - 30)
		t.expect(not open and left == 30, "30s out it waits for the lobby")
		t.expect(select(1, Rules.race({}, 0)) == false, "no block: never open")
		local prizes =
			Rules.racePrizes({ minigames = { race = { prizes = { 9, 4 }, currency = "Gems" } } })
		t.expect(prizes.prizes[1] == 9 and prizes.prizes[2] == 4, "podium order")
		t.expect(prizes.currency == "Gems", "the prize currency")
	end)

	t.test("a window at least as long as the interval is a spec error", function()
		local _, errors = loadSpec({ pinata = { every = 100, window = 100 } })
		t.expect(
			errors and table.concat(errors, ","):find("pinata.window", 1, true) ~= nil,
			"window >= every is flagged"
		)
		_, errors = loadSpec({ gust = { every = 30, window = 30 } })
		t.expect(
			errors and table.concat(errors, ","):find("gust.window", 1, true) ~= nil,
			"gust window >= every is flagged"
		)
	end)

	t.test("the piñata clock opens its window, then waits for the next", function()
		local config = { minigames = { pinata = { every = 600, window = 60 } } }
		local on, left = Rules.pinata(config, 600 * 3 + 10)
		t.expect(on and left == 590, "10s into a round it runs, 590s to the next")
		on, left = Rules.pinata(config, 600 * 3 + 65)
		t.expect(not on and left == 535, "65s in it waits out the interval")
		t.expect(select(1, Rules.pinata({}, 0)) == false, "no block: never on")
	end)

	t.test("the pot splits into equal orbs of at least one train", function()
		local config =
			{ minigames = { pinata = { hits = 150, orbs = 10, pot = 60, every = 1, window = 1 } } }
		t.expect(Rules.pinataHits(config) == 150, "hits come from the block")
		-- The round's HP scales with who's online at spawn, floored at one player's share.
		t.expect(Rules.pinataHits(config, 20) == 300, "twice the server asks twice the hits")
		t.expect(Rules.pinataHits(config, 5) == 75, "half a server halves the round")
		t.expect(Rules.pinataHits(config, 0) == 15, "the floor is one player's share")
		t.expect(Rules.pinataOrb(config) == 6, "60 over 10 orbs is 6 each")
		config.minigames.pinata.pot, config.minigames.pinata.orbs = 7, 10
		t.expect(Rules.pinataOrb(config) == 1, "a thin pot still pays one train an orb")
	end)

	t.test("the obby chest is a per-zone, per-player cooldown", function()
		local config = { minigames = { obby = { cooldown = 600, reward = 40 } } }
		t.expect(Rules.obbyReward(config) == 40, "reward comes from the block")
		local data = { obby = { meadow = 1000 } }
		t.expect(Rules.obbyLeft(data, config, "meadow", 1300) == 300, "300s left on meadow")
		t.expect(Rules.obbyLeft(data, config, "cliffs", 1300) == 0, "a new zone is ready")
		t.expect(Rules.obbyLeft({}, config, "meadow", 1300) == 0, "no claims yet: ready")
	end)
end
