-- RaceHud (#1756 R-HUD): Sky Race overlay on Game (never HUD) — minimap strip,
-- Missed ring + arrow, Wrong way, and Return to course countdown.
local fs = require("@lune/fs")

return function(t)
	t.test("mounts on Game, reads RaceFly attributes, and gates on race sync", function()
		local hud = fs.readFile("templates/simulator/src/client/ui/RaceHud.luau")
		t.expect(hud:find('d.layer("Game")', 1, true) ~= nil, "mounts on Game")
		t.expect(hud:find('layer("HUD")', 1, true) == nil, "never mounts on HUD")
		for _, tok in
			{
				'"RaceMissed"',
				'"RaceWrongWay"',
				'"RaceReturn"',
				"Missed ring ↺",
				"Wrong way",
				"Return to course %d",
				'state.phase == "count"',
				"RaceMinimap",
				"RingArrow",
			}
		do
			t.expect(hud:find(tok, 1, true) ~= nil, `has {tok}`)
		end
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(view:find('state.id ~= "race"', 1, true) ~= nil, "gates on race id")
		t.expect(view:find("S.origin(pad, CFrame)", 1, true) ~= nil, "ring origin")
		t.expect(view:find("S.ring(track, k)", 1, true) ~= nil, "ring positions")
	end)
end
