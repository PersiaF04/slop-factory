-- Patchwork Climb's run server (#1756 O2): a run enters on the first flag, counts flags
-- in order only, finishes at the chest with its stars, forgives a fall below the course
-- (one death, back on the flag) and ends on a walk-out, an exit or a drop. The session
-- attribute marks the climber while the run is live.
local Obby = require("../templates/simulator/src/server/Obby")
local ObbyStage = require("../templates/simulator/src/shared/ObbyStage")

local COURSES = {
	z1 = {
		n = 2,
		steps = { { x = 0, y = 20, z = 0 }, { x = 12, y = 26, z = 0 }, { x = 24, y = 32, z = 0 } },
		floor = 16, -- just under the first flag
		radius = 60,
	},
}

local function world()
	local w = { clock = 0, where = {}, feeds = {}, last = {}, attr = {}, done = {} }
	w.obby = Obby.new(ObbyStage, COURSES, {
		at = function(p)
			return w.where[p]
		end,
		place = function(p, at)
			w.where[p] = { x = at.x, y = at.y, z = at.z }
		end,
		send = function(p, state)
			table.insert(w.feeds, { p, state })
			w.last[p] = state
		end,
		session = { -- shared/MinigameSession's shape, recorded per player
			enter = function(p, id)
				w.attr[p] = id
			end,
			leave = function(p)
				w.attr[p] = nil
			end,
		},
		now = function()
			return w.clock
		end,
		finished = function(p, zone, result)
			table.insert(w.done, { player = p, zone = zone, result = result })
		end,
		seed = function()
			return 5
		end,
	})
	return w
end

return function(t)
	t.test("the first flag enters and marks; flags count in order only", function()
		local w = world()
		w.where.ana = { x = 0, y = 20, z = 0 }
		w.obby.step("ana", "z1", 3) -- a mid-course flag without a run: ignored
		t.expect(not w.attr.ana and not w.last.ana, "no run before flag 1")
		w.obby.step("ana", "z1", 1)
		local hud = w.last.ana.hud
		t.expect(
			w.attr.ana == "obby"
				and hud
				and hud.stage == 2
				and hud.checkpoint == 1
				and hud.of == 3
				and hud.deaths == 0,
			"entered, marked and on flag 1 of 3"
		)
		w.obby.step("ana", "z1", 3)
		t.expect(w.last.ana.hud.checkpoint == 1, "skipping ahead doesn't count")
		w.obby.step("ana", "z1", 2)
		t.expect(w.last.ana.hud.checkpoint == 2, "the next flag counts")
	end)

	t.test("the chest finishes a live run with stars; bare hands get the plain claim", function()
		local w = world()
		w.where.ana = { x = 0, y = 20, z = 0 }
		w.obby.step("ana", "z1", 1)
		w.clock = 30
		w.obby.step("ana", "z1", 2)
		w.obby.chest("ana", "z1")
		local r = w.done[1].result
		t.expect(
			not w.attr.ana and r and r.checkpoint == 2 and r.time == 30 and r.stars >= 1,
			"finished and unmarked"
		)
		t.expect(w.last.ana.hud == nil and w.last.ana.result == r, "the feed hides and reports")
		w.obby.chest("bo", "z1") -- no run: the old cooldown claim, no session churn
		t.expect(w.done[2].result == nil and w.done[2].player == "bo", "plain claim passes")
	end)

	t.test("a fall costs one death and re-flags; a walk-out ends the run", function()
		local w = world()
		w.where.ana = { x = 0, y = 20, z = 0 }
		w.obby.step("ana", "z1", 1)
		w.obby.step("ana", "z1", 2)
		w.where.ana = { x = 14, y = 4, z = 0 } -- slipped below the course
		w.obby.tick()
		t.expect(w.last.ana.hud.deaths == 1 and w.where.ana.y == 26, "a fall, back on flag 2")
		t.expect(w.attr.ana == "obby", "still climbing")
		w.where.ana = { x = 500, y = 40, z = 0 } -- walked away from the course
		w.obby.tick()
		t.expect(not w.attr.ana and not w.last.ana.hud, "out of bounds ends the run")
	end)

	t.test("an exit or a drop ends the run and unmarks", function()
		local w = world()
		w.where.ana = { x = 0, y = 20, z = 0 }
		w.obby.step("ana", "z1", 1)
		w.obby.leave("ana")
		t.expect(not w.attr.ana and not w.last.ana.hud, "the run's over")
		-- And the clock rides the feed: a tick pushes the elapsed time.
		w.where.bo = { x = 0, y = 20, z = 0 }
		w.obby.step("bo", "z1", 1)
		w.clock = 12
		w.obby.tick()
		t.expect(w.last.bo.hud.time == 12, "the clock is the server's")
	end)
end
