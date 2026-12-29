-- Sky Obby sessions (#1800): the climb is the session — a player's root inside a course's
-- bounding box marks them, off it clears, and only the obby's own mark.
local roblox = require("@lune/roblox")
local ObbySession = require("../templates/simulator/src/server/ObbySession")
local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")

local v = roblox.Vector3.new

local function fakePlayer()
	local attrs = {}
	return {
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, val)
			attrs[k] = val
		end,
	}
end

return function(t)
	t.test("on the course: the bounding box, its lip and its rise", function()
		local centre, size = v(0, 60, 0), v(50, 80, 50)
		t.expect(ObbySession.onCourse(centre, size, v(0, 60, 0)), "centre")
		t.expect(ObbySession.onCourse(centre, size, v(38, 60, 0)), "lip of 14")
		t.expect(not ObbySession.onCourse(centre, size, v(40, 60, 0)), "past it")
		t.expect(ObbySession.onCourse(centre, size, v(0, 115, 0)), "near the chest")
		t.expect(not ObbySession.onCourse(centre, size, v(0, 130, 0)), "over the rise")
		t.expect(not ObbySession.onCourse(centre, size, v(0, -20, 0)), "fell below it")
	end)
	t.test("the mark: on a course enters, off it leaves, only its own", function()
		local player = fakePlayer()
		local courses = { { centre = v(0, 60, 0), size = v(50, 80, 50) } }
		ObbySession.mark(MinigameSession, courses, player, v(10, 60, 0))
		t.expect(MinigameSession.active(player) == "obby", "climbing marks")
		ObbySession.mark(MinigameSession, courses, player, v(10, 60, 0))
		t.expect(MinigameSession.active(player) == "obby", "still on it")
		ObbySession.mark(MinigameSession, courses, player, v(200, 0, 200))
		t.expect(MinigameSession.active(player) == nil, "off it clears")
		MinigameSession.enter(player, "dive")
		ObbySession.mark(MinigameSession, courses, player, v(200, 0, 200))
		t.expect(MinigameSession.active(player) == "dive", "another game's mark stands")
		ObbySession.mark(MinigameSession, courses, player, v(10, 60, 0))
		t.expect(MinigameSession.active(player) == "dive", "and isn't stolen")
	end)
	t.test("no character is off every course", function()
		local player = fakePlayer()
		MinigameSession.enter(player, "obby")
		ObbySession.mark(MinigameSession, {}, player, nil)
		t.expect(MinigameSession.active(player) == nil, "a respawn drops the mark")
	end)
end
