-- RaceHud (#1756 R-HUD): Sky Race overlay on Game (never HUD) — off-course
-- alerts (Missed ring + arrow, Wrong way, Return to course countdown). The
-- racer progress strip lives in ui/RaceMinimap, not here.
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
				"RingArrow",
			}
		do
			t.expect(hud:find(tok, 1, true) ~= nil, `has {tok}`)
		end
		-- The old in-strip dot bar is retired: ui/RaceMinimap owns racer progress.
		for _, tok in { 'Name = "RaceMinimap"', "RacerDot", "updateDots" } do
			t.expect(hud:find(tok, 1, true) == nil, `no {tok} — ui/RaceMinimap owns the strip`)
		end
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(view:find('state.id ~= "race"', 1, true) ~= nil, "gates on race id")
		t.expect(view:find("S.origin(pad, CFrame)", 1, true) ~= nil, "ring origin")
		t.expect(view:find("S.ring(track, k)", 1, true) ~= nil, "ring positions")
	end)
end
