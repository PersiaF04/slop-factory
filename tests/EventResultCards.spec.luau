-- Event result cards (#1756 bug 5): Sky Rings, Storm Piñata and Gust Catch end on the
-- shared ResultCard — each pushes a MinigameResult the client plays, with `result.go`
-- routing a windowed event's Again through GoMinigame. The card itself is covered by
-- UiResultCard.spec; here the wiring and the safe area.
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")

local function has(path, s)
	return string.find(fs.readFile(path), s, 1, true) ~= nil
end

return function(t)
	t.test("the three games' results route to the shared card", function()
		local mount = "templates/simulator/src/client/ui/MinigameResult.luau"
		t.expect(
			has(mount, "elseif result.go then") and has(mount, "GoMinigame"),
			"a windowed event's Again travels through GoMinigame"
		)
		t.expect(
			has("templates/simulator/src/client/RingsTutor.luau", 'result.id == "rings"'),
			"the rings result plays through the tutor"
		)
		t.expect(
			has("templates/simulator/src/server/StarfallRound.luau", "card = true"),
			"Starfall Catch opts in"
		)
		local server = "templates/simulator/src/server/init.server.luau"
		local boards = "templates/simulator/src/server/BoardsServer.luau"
		t.expect(
			has(server, 'result.go = "pinata"') and has(boards, 'result.go = "gust"'),
			"the pinata and gust payloads name their Again travel"
		)
	end)

	-- The shared card's render — stars, score, Again/Leave — is covered end to end by
	-- UiResultCard.spec; the per-game specs assert each game's own payload.

	t.test("the result card's slot sits inside the landscape-phone safe area", function()
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.mgResult, area)
		t.expect(r.x >= area.x and r.y >= area.y, "top-left inside")
		t.expect(
			r.x + r.width <= area.x + area.width and r.y + r.height <= area.y + area.height,
			"bottom-right inside"
		)
	end)
end
