-- Live ops save defaults (#335): the four multiplier templates keep the daily streak in
-- their save defaults with LiveOps.defaults' shape, so a fresh save claims day 1 and an
-- old save (with or without a streak) migrates to it. Fixtures live in tests/fixtures/saves.
local DailyStreak = require("../packages/framework/src/DailyStreak")
local LiveOps = require("../packages/framework/src/LiveOps")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local TEMPLATES =
	{ "simulator", "tycoon", "grow", "collector", "obby", "raise", "defense", "fighter", "rpg" }
local MODULE = { defense = "Meta" } -- templates whose save schema lives outside Rules.luau
local STREAK = { currency = "Coins", rewards = { 10, 20 }, resetHourUtc = 0 }

local function schema(template: string)
	local config = require(`../templates/{template}/src/shared/Config`)
	local rules = require(`../templates/{template}/src/shared/{MODULE[template] or "Rules"}`)
	return SaveSchema.new({
		version = config.saveVersion,
		defaults = rules.defaults(config),
		migrations = rules.migrations,
	}),
		rules.defaults(config)
end

return function(t)
	for _, template in TEMPLATES do
		t.test(`{template}: save defaults hold the live ops streak, never claimed`, function()
			local _, defaults = schema(template)
			for key, value in LiveOps.defaults().daily do
				t.expect(type(defaults.daily) == "table", `{template} defaults lack daily`)
				t.expect(typeof(defaults.daily[key]) == typeof(value), `daily.{key} type`)
			end
			t.expect(defaults.daily.streak == 0 and defaults.daily.day < 0, "never claimed")
			t.expect(DailyStreak.next(STREAK, defaults, 100 * 86400) == 1, "fresh save: day 1")
		end)

		t.test(`{template}: a v1 save migrates and keeps a streak it already had`, function()
			local s = schema(template)
			local bare = assert(s:load({ currencies = {}, inventory = {} }))
			t.expect(bare.daily.streak == 0 and bare.daily.day < 0, "no streak yet: unclaimed")
			local kept = assert(
				s:load({ currencies = {}, inventory = {}, daily = { day = 99, streak = 3 } })
			)
			t.expect(kept.daily.day == 99 and kept.daily.streak == 3, "claimed streak kept")
			t.expect(DailyStreak.next(STREAK, kept, 100 * 86400) == 4, "streak goes on")
		end)
	end
end
