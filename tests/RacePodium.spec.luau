-- RacePodium (#1756 R-PODIUM): Game mount layer (never HUD), 8-racer order + player highlight, result gating.
local fs = require("@lune/fs")
local FakeUi = require("./FakeUi")
local CutscenePath = require("../templates/simulator/src/shared/CutscenePath")
local RaceBot = require("../templates/simulator/src/shared/RaceBot")
local RaceCard = require("../templates/simulator/src/client/ui/RaceCard")
local RacePodium = require("../templates/simulator/src/client/RacePodium")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("RaceCard mounts on Game (never HUD) and lists all 8 racers in order", function()
		local rbx, made = FakeUi.world()
		local mounted, noop = "", function() end
		local d: any =
			{ rbx = rbx, theme = Theme, fit = noop, slots = { raceCard = {} }, phone = true }
		d.close, d.motion, d.again, d.leave = "×", { scale = noop, tween = noop }, noop, noop
		d.layer = function(n: string)
			mounted = n
			return {}
		end
		local card = RaceCard.new(d)
		t.expect(mounted == "Game", `expected Game layer, got {mounted}`)
		local list = { { place = 2, name = "Hero", bot = false, you = true } }
		for i, p in { 1, 3, 4, 5, 6, 7, 8 } do
			list[#list + 1] = { place = p, name = RaceBot.NAMES[i], bot = true }
		end
		card.result({ place = 2, time = 81.5, standings = list })
		local by: { [string]: any } = {}
		for _, n in made do
			by[n.Name] = n
		end
		local r1, r2, r8 = by.Racer1, by.Racer2, by.Racer8
		t.expect(by.Standings.Visible and r1.Text == "1st Patch (Bot)", "1st sorted")
		t.expect(r2.Text == "2nd Hero" and r2.BackgroundTransparency == 0, "player highlighted")
		t.expect(r1.BackgroundTransparency > 0 and r8.Text == "8th Stitch (Bot)", "8th sorted")
	end)

	t.test("RacePodium gates on race + result and builds a brief CutscenePath shot", function()
		local src = fs.readFile("templates/simulator/src/client/RacePodium.luau")
		t.expect(src:find('state.id ~= "race"', 1, true) ~= nil, "filters to race")
		t.expect(src:find('state.phase ~= "result"', 1, true) ~= nil, "gates on result")
		t.expect(src:find("CutscenePlayer", 1, true) ~= nil, "uses CutscenePlayer")
		t.expect(src:find('layer("HUD")', 1, true) == nil, "never mounts on HUD")
		local path = RacePodium.path({ x = 10, y = 20, z = 30 })
		local ok, err = CutscenePath.validate(path)
		t.expect(ok and CutscenePath.duration(path) <= 4, err or "valid brief shot")
	end)
end
