local Config = require("../templates/tame/src/shared/Config")
local GameFeel = require("./GameFeel")
local Rules = require("../templates/tame/src/shared/Rules")

return function(t)
	t.test("tames pop, rarer tames are a wow, and a miss is the funny fail", function()
		t.expect(Rules.outcomeFeel(Config, "tamed", "puddle_newt") == "reward")
		t.expect(Rules.outcomeFeel(Config, "tamed", "frost_owl") == "wow")
		t.expect(Rules.outcomeFeel(Config, "tamed", "star_stag") == "wow")
		t.expect(Rules.outcomeFeel(Config, "missed", "star_stag") == "fail")
		t.expect(Rules.outcomeFeel(Config, "cooling down", "star_stag") == nil)
	end)

	t.test("every outcome the server sends has player text", function()
		t.expect(Rules.outcomeText("tamed", "Frost Owl") == "Frost Owl tamed!")
		t.expect(
			Rules.outcomeText("missed", "Ember Fox")
				== "Ember Fox zoomed off, cartoon-style! Try again"
		)
		for outcome in Rules.OUTCOME do
			t.expect(Rules.outcomeText(outcome, "X") ~= "", outcome)
		end
	end)

	t.test("the tame client answers tames, misses, level-ups and daily claims", function()
		local gaps =
			GameFeel.missing(GameFeel.client("tame"), { "Tame", "Miss", "LevelUp", "Daily", "Tap" })
		t.expect(#gaps == 0, table.concat(gaps, ", "))
	end)
end
