-- Gust Riding's server half (#852): the server clock decides perfect or miss, pays through the
-- injected Train gain path, sets GustCombo and GustPerfect, and publishes the schedule.
local fs = require("@lune/fs")
local Gusts = require("../templates/simulator/src/server/Gusts")
local Rules = require("../templates/simulator/src/shared/Rules")

local CONFIG = { gust = { every = 30, jitter = 5, window = 1.2 } }
local SEED = 4242

local function fakePlayer(): any
	local player = { attributes = {} }
	function player.SetAttribute(self, key, value)
		self.attributes[key] = value
	end
	return player
end

local function setup(): (any, { any }, (number) -> ())
	local clock, paid = 0, {}
	local gusts = Gusts.new(CONFIG, Rules, {
		seed = SEED,
		now = function()
			return clock
		end,
		pay = function(player, _data, multiplier)
			table.insert(paid, { player = player, multiplier = multiplier })
		end,
	})
	return gusts, paid, function(t)
		clock = t
	end
end

return function(t)
	t.test("a pull in a gust pays x3 then x4 on the server's clock; a miss pays x1", function()
		local gusts, paid, at = setup()
		local player = fakePlayer()
		at(Rules.nextGust(CONFIG, SEED, 50) + 0.2)
		t.expect(gusts.pull(player, {}, 1).perfect and paid[1].multiplier == 3)
		t.expect(player.attributes.GustCombo == 1 and player.attributes.GustPerfect == true)
		at(Rules.nextGust(CONFIG, SEED, 80) + 0.2)
		t.expect(gusts.pull(player, {}, 1).multiplier == 4 and player.attributes.GustCombo == 2)
		at(Rules.nextGust(CONFIG, SEED, 80) + 10)
		t.expect(not gusts.pull(player, {}, 1).perfect and paid[3].multiplier == 1)
		t.expect(player.attributes.GustCombo == 0 and player.attributes.GustPerfect == false)
	end)

	t.test("a rejected hold pays nothing and sets nothing", function()
		local gusts, paid, at = setup()
		local player = fakePlayer()
		at(Rules.nextGust(CONFIG, SEED, 50) + 0.2)
		local result, why = gusts.pull(player, {}, 0.05)
		t.expect(result == nil and why == "short" and #paid == 0)
		t.expect(player.attributes.GustCombo == nil, "no attribute for a rejected pull")
	end)

	t.test("combos are per player and forgotten on leave", function()
		local gusts, _, at = setup()
		local ana, bob = fakePlayer(), fakePlayer()
		at(Rules.nextGust(CONFIG, SEED, 50) + 0.2)
		gusts.pull(ana, {}, 1)
		t.expect(gusts.pull(bob, {}, 1).combo == 1, "bob's own combo")
		gusts.forget(ana)
		at(Rules.nextGust(CONFIG, SEED, 80) + 0.2)
		t.expect(gusts.pull(ana, {}, 1).combo == 1, "a rejoin starts fresh")
	end)

	t.test("sync publishes this server's seed and the next gust", function()
		local gusts, _, at = setup()
		at(100)
		local sync = gusts.sync()
		t.expect(sync.seed == SEED and sync.next == Rules.nextGust(CONFIG, SEED, 100))
		t.expect(sync.next > 100)
	end)

	t.test(
		"the server wires Pull with its own rate limit, keeps Train, never trusts a time",
		function()
			local source = fs.readFile("templates/simulator/src/server/init.server.luau")
			t.expect(source:find('remote("Train"', 1, true) ~= nil, "Train still pays x1")
			t.expect(source:find('remote("Pull", { "number(0, 60)" }', 1, true) ~= nil, "hold only")
			t.expect(source:find("RateLimit.new(2, 1 / Rules.PULL.gap)", 1, true) ~= nil)
			t.expect(source:find('SetAttribute("GustSeed"', 1, true) ~= nil)
			t.expect(source:find('SetAttribute("GustNext"', 1, true) ~= nil)
		end
	)
end
