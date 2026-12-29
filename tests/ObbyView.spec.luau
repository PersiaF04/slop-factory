-- ObbyView (#1800): init mounts the view inside the obby gate; ObbyHud rides the Game
-- layer (the plaza HUD yields while the run's session attribute is set, #1922's rule)
-- and ObbySync's { hud, mode } feed drives render — nil hides the card, clock and pips.
local fs = require("@lune/fs")

return function(t)
	t.test("init mounts ObbyView inside the minigames.obby gate", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local at = init:find("-- Patchwork Climb (#1756 O4, #1800)", 1, true)
		t.expect(at ~= nil, "the mount block")
		local body = init:sub(at, at + 500)
		t.expect(
			body:find("Rules.minigames(Config).obby", 1, true) ~= nil,
			"gated on the obby spec"
		)
		t.expect(
			body:find("require(script.ObbyView).mount(env, remotes)", 1, true) ~= nil,
			"the mount"
		)
	end)

	t.test("the view feeds render from ObbySync and sends no intents", function()
		local view = fs.readFile("templates/simulator/src/client/ObbyView.luau")
		t.expect(view:find('WaitForChild("ObbySync")', 1, true) ~= nil, "the remote")
		t.expect(
			view:find("hud.render(state.hud, state.mode)", 1, true) ~= nil,
			"hud and mode reach render"
		)
		t.expect(view:find("FireServer", 1, true) == nil, "server-only channel")
	end)

	t.test("the in-run HUD mounts on the Game layer, not the plaza HUD", function()
		local hud = fs.readFile("templates/simulator/src/client/ui/ObbyHud.luau")
		t.expect(hud:find('layers.get("Game")', 1, true) ~= nil, "the Game layer")
		t.expect(hud:find('layers.get("HUD")', 1, true) == nil, "off the plaza HUD")
	end)
end
