local Config = require("../templates/defense/src/shared/Config")
local Goals = require("../templates/defense/src/shared/Goals")
local Meta = require("../templates/defense/src/shared/Meta")

local LOBBY = { wave = 0, lives = 0, cash = {}, towers = {}, enemies = {} }

return function(t)
	t.test(
		"a new player is sent into a match, with a loadout milestone as the long goal",
		function()
			local profile = Meta.defaults(Config)
			local goal = Goals.short(Config, profile, 0, LOBBY)
			t.expect(goal == "Start a match: +10 Coins a wave", goal)
			t.expect(Goals.long(Config, profile) == "Loadout to Lv 5: 0/1 units")
		end
	)

	t.test("in a match the short goal is the next wave to send or clear", function()
		local profile = Meta.defaults(Config)
		local match = { wave = 0, lives = 20, cash = {}, towers = {}, enemies = {} }
		t.expect(Goals.short(Config, profile, 0, match) == "Send wave 1 of 10")
		match.wave, match.enemies = 3, { e1 = { progress = 0 } }
		t.expect(Goals.short(Config, profile, 0, match) == "Clear wave 3 of 10")
		match.enemies = {}
		t.expect(Goals.short(Config, profile, 0, match) == "Send wave 4 of 10")
		match.result = "won"
		t.expect(Goals.short(Config, profile, 0, match) == "Start a match: +10 Coins a wave")
	end)

	t.test("the cheapest affordable loadout level-up comes first", function()
		local profile = {
			units = { pebble_flinger = 3, frost_fern = 1 },
			loadout = { "pebble_flinger", "frost_fern" },
		}
		t.expect(Goals.short(Config, profile, 99, LOBBY) == "Start a match: +10 Coins a wave")
		t.expect(Goals.short(Config, profile, 100, LOBBY) == "Level up Frost Fern to Lv 2")
		t.expect(Goals.long(Config, profile) == "Loadout to Lv 5: 0/2 units")
	end)

	t.test("without ascension: every owned unit maxed, then the hardest difficulty", function()
		local config = table.clone(Config)
		config.levels = table.clone(Config.levels)
		config.levels.ascend = nil
		local profile =
			{ units = { pebble_flinger = 10, frost_fern = 4 }, loadout = { "pebble_flinger" } }
		t.expect(Goals.long(config, profile) == "Every unit to Lv 10: 1/2")
		profile.units.frost_fern = 10
		t.expect(Goals.long(config, profile) == "Win on Hard with a maxed loadout")
	end)

	t.test("a running daily streak previews tomorrow's reward", function()
		local profile = Meta.defaults(Config)
		t.expect(not Goals.hud(Config, profile, 0, LOBBY):find("streak"))
		profile.streak, profile.tomorrow = 2, 100
		local text = Goals.hud(Config, profile, 0, LOBBY)
		t.expect(text:find("Day 2 streak: %+100 Coins tomorrow") ~= nil, text)
	end)

	t.test("a maxed loadout always has the ascension to aim for", function()
		local profile = { units = { pebble_flinger = 10 }, loadout = { "pebble_flinger" } }
		t.expect(Goals.long(Config, profile) == "Ascend a Lv 10 unit: +25% Coins for good")
	end)

	t.test("a running weekend event shows its boost", function()
		local profile = Meta.defaults(Config)
		t.expect(not Goals.hud(Config, profile, 0, LOBBY, 0):find("Weekend"))
		local text = Goals.hud(Config, profile, 0, LOBBY, 1)
		t.expect(text:find("Weekend event: x2 match Coins", 1, true) ~= nil, text)
	end)

	t.test("a return shows what the overnight cache paid", function()
		local profile = Meta.defaults(Config)
		profile.away = 240
		local text = Goals.hud(Config, profile, 0, LOBBY)
		t.expect(text:find("While you were away: +240 Coins", 1, true) ~= nil, text)
	end)

	t.test("every reachable lobby state shows both goals and never a paid summon", function()
		for level = 1, Config.levels.max do
			for _, coins in { 0, 50, 10000 } do
				local profile =
					{ units = { pebble_flinger = level }, loadout = { "pebble_flinger" } }
				local text = Goals.hud(Config, profile, coins, LOBBY)
				t.expect(
					#Goals.short(Config, profile, coins, LOBBY) > 0
						and #Goals.long(Config, profile) > 0
				)
				t.expect(not text:find(Config.summon.currency), text)
			end
		end
	end)
end
