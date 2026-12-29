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
		t.expect(view:find("hud.render({ phase", 1, true) == nil, "lobby card owns pre-race")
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

	-- PlazaHide (#1893): one rule hides the plaza HUD and menu icons in every minigame; the
	-- Defence capture of 12-29 showed the plaza HUD over a game that never got the race's copy.
	t.test("the plaza HUD hides for every minigame session, and games draw on Game", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local at = init:find("-- PlazaHide (#1893)", 1, true)
		t.expect(at ~= nil, "the PlazaHide rule")
		local body = init:sub(at, at + 700)
		t.expect(
			body:find("watch(player, MinigameSession.ATTR", 1, true) ~= nil,
			"on the attribute"
		)
		t.expect(body:find("hudGui.Enabled = not active", 1, true) ~= nil, "the HUD hides")
		t.expect(body:find("env.menus(not active)", 1, true) ~= nil, "the menu icons hide")
		local view = fs.readFile("templates/simulator/src/client/RaceView.luau")
		t.expect(view:find("hudGui.Enabled", 1, true) == nil, "no per-game copy of the rule")
		local hud = fs.readFile("templates/simulator/src/client/ui/RaceHud.luau")
		t.expect(hud:find('d.layer("Panels")', 1, true) ~= nil, "race UI rides Panels")
		-- Every game's client and ui file, found by its name, so a new one is checked too
		-- (the Dive HUD slipped past a hand-written list).
		local GAME = { "Defence", "Dive", "Raid", "Starfall", "Catch", "Obby", "Race", "Pinata" }
		local checked = 0
		for _, dir in { "templates/simulator/src/client", "templates/simulator/src/client/ui" } do
			for _, name in fs.readDir(dir) do
				local isGame = false
				for _, prefix in GAME do
					isGame = isGame or name:sub(1, #prefix) == prefix
				end
				if isGame and name:match("%.luau$") then
					checked += 1
					local src = fs.readFile(`{dir}/{name}`)
					local onHud = src:find('get("HUD")', 1, true)
						or src:find('layer("HUD")', 1, true)
					t.expect(onHud == nil, `{name} stays off the plaza HUD`)
				end
			end
		end
		t.expect(checked > 30, `the scan found the game files ({checked})`)
	end)
end
