-- RaceView (#1862 R2b): init mounts it inside the race gate on MinigameSync; the view
-- filters id == "race", binds BOOST over the jump inputs while racing, routes results
-- to the card, and the three slots draw as front overlays.
local fs = require("@lune/fs")
local Slots = require("../templates/simulator/src/shared/Slots")

return function(t)
	t.test("the view sinks jump for BOOST while racing and filters the sync", function()
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(view:find('state.id ~= "race"', 1, true) ~= nil, "filters to the race")
		t.expect(view:find("Enum.KeyCode.Space", 1, true) ~= nil, "Space")
		t.expect(view:find("Enum.KeyCode.ButtonA", 1, true) ~= nil, "ButtonA")
		t.expect(
			view:find('unbind(ContextActionService, "RaceBoost")', 1, true) ~= nil,
			"unbinds after"
		)
		t.expect(view:find("card.result(state.result)", 1, true) ~= nil, "the card")
		t.expect(view:find("card.hide()", 1, true) ~= nil, "the card only lives in result")
	end)

	t.test("the iPad sweep: live jump placement, the tablet scale and PaperPanel", function()
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(
			view:find("ThumbPad.JUMP", 1, true) ~= nil and view:find("d.jump", 1, true) ~= nil,
			"BOOST places off the live jump button"
		)
		t.expect(view:find("d.scale", 1, true) ~= nil, "the row takes the device scale")
		t.expect(
			view:find("HUD_TEXT.close", 1, true) ~= nil and view:find("d.paper", 1, true) ~= nil,
			"the card rides PaperPanel"
		)
	end)

	t.test("the race HUD slots are front overlays", function()
		for _, name in { "raceCount", "raceCard" } do
			local s = (Slots :: any)[name]
			t.expect(s and s.overlay and s.group == "front" and s.race, name)
		end
	end)

	t.test("the main HUD's ScreenGui hides for the run (#1881 capture)", function()
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(view:find("hudGui.Enabled", 1, true) ~= nil, "the HUD layer toggles")
		local hud = fs.readFile("templates/simulator/src/client/ui/RaceHud.luau")
		t.expect(hud:find('d.layer("Panels")', 1, true) ~= nil, "race UI rides Panels")
	end)
end
