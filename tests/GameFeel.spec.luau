-- Fails when a template's core action has no game feel. PENDING lists templates not yet
-- lifted to the #295 bar; it only goes down: a lifted template must leave it.
local fs = require("@lune/fs")
local GameFeel = require("./GameFeel")

local PENDING = {
	simulator = true,
	tycoon = true,
	obby = true,
	collector = true,
	grow = true,
	raise = true,
	tame = true,
	rng = true,
	defense = true,
	rpg = true,
	fighter = true,
}

return function(t)
	t.test("finds core actions without a Feedback.play call", function()
		local source =
			'Feedback.play(gui, "Train", "tap", { target = b })\nremotes.Hatch:FireServer()'
		t.expect(table.concat(GameFeel.missing(source, { "Train", "Hatch" }), ",") == "Hatch")
		t.expect(#GameFeel.missing('Feedback.play(gui,"Hatch","wow")', { "Hatch" }) == 0)
	end)

	for _, template in fs.readDir("templates") do
		t.test(`{template}: every core action has feedback`, function()
			local actions = GameFeel.CORE[template]
			t.expect(actions ~= nil, `add {template}'s core actions to GameFeel.CORE`)
			local gaps = GameFeel.missing(GameFeel.client(template), actions or {})
			if PENDING[template] then
				t.expect(#gaps > 0, `{template} has full game feel: remove it from PENDING`)
			else
				t.expect(#gaps == 0, `no Feedback.play for {table.concat(gaps, ", ")}`)
			end
		end)
	end
end
