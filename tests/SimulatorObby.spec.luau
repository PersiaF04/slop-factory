-- Obby (#1756 O2): session bounds and the hud feed over a zone's Step course — enter on
-- Step1 or the chest, checkpoints in order, the chest finishes, fall-out, walking
-- off or dropping leaves; every hud number is the server's.
local roblox = require("@lune/roblox")
local Obby = require("../templates/simulator/src/server/Obby")
local ObbySession = require("../templates/simulator/src/server/ObbySession")
local ObbyWorld = require("../templates/simulator/src/server/ObbyWorld")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local function rig()
	local s = {
		attr = {} :: { [any]: string? },
		sent = {} :: { { any } },
		save = { tutorials = { obby = true } }, -- normal rigs are past the guided run
		records = 0,
		now = 100.0,
		at = roblox.Vector3.new(0, 50, 0) :: any,
	}
	local course = {}
	function course.GetBoundingBox()
		return roblox.CFrame.new(0, 50, 0), roblox.Vector3.new(60, 40, 60)
	end
	local tutorial = Tutorials.new({
		save = function()
			return s.save
		end,
		push = function() end,
	})
	local obby = Obby.new({
		session = {
			enter = function(player, id)
				s.attr[player] = id
			end,
			leave = function(player)
				s.attr[player] = nil
			end,
		},
		send = function(_, state)
			table.insert(s.sent, state)
		end,
		now = function()
			return s.now
		end,
		at = function()
			return s.at
		end,
		course = function()
			return course
		end,
		stage = function()
			return 2
		end,
		steps = function()
			return ObbyWorld.STEPS -- the built course's checkpoint count (21 since #1756 O3)
		end,
		tutorial = tutorial,
		checkpoint = function(_, k) -- Step{k} climbs 2 studs a step from y 32
			return roblox.Vector3.new(0, 30 + 2 * k, 0)
		end,
		respawn = function(_, at)
			s.respawned = at
		end,
		record = function(_, result)
			s.records += 1
			return { id = "obby", stars = result.stars }
		end,
		atlas = function()
			return s.level
		end,
		report = function(_, run)
			s.report = run
		end,
	})
	s.obby, s.tutorial = obby, tutorial
	return s
end

return function(t)
	t.test("the first step marks the session and pushes the hud feed", function()
		local s = rig()
		t.expect(s.attr.ana == nil, "not in a session yet")
		s.obby.step("ana" :: any, "meadow", 1)
		t.expect(s.attr.ana == "obby", "entered on the first step")
		local last = s.sent[#s.sent]
		t.expect(
			last.hud ~= nil
				and last.hud.stage == 2
				and last.hud.checkpoint == 1
				and last.hud.of == 21
				and last.hud.par == 147, -- 21 x 7 s: 3x the old 7-step course's 49 s par
			"hud carries stage, checkpoint, of and par"
		)
	end)

	t.test("checkpoints count in order only; the chest finishes and leaves", function()
		local s = rig()
		s.obby.step("ana" :: any, "meadow", 1)
		s.obby.step("ana" :: any, "meadow", 4) -- skipping ahead doesn't count
		t.expect(s.sent[#s.sent].hud.checkpoint == 1, "step 4 skipped")
		s.now += 30
		s.obby.step("ana" :: any, "meadow", 2)
		s.obby.step("ana" :: any, "meadow", 3)
		s.obby.step("ana" :: any, "meadow", 4)
		t.expect(s.sent[#s.sent].hud.checkpoint == 4, "in order now")
		s.obby.chest("ana" :: any, "other")
		t.expect(s.attr.ana == "obby", "another course's chest cannot finish the run")
		s.obby.chest("ana" :: any, "meadow")
		t.expect(s.attr.ana == nil, "left on the chest")
		local last = s.sent[#s.sent]
		t.expect(
			last.hud == nil and last.ended == "chest" and last.result.stars >= 1,
			"the result ride the last push"
		)
		t.expect(last.result.time == 130 - 100, "the run clock")
	end)

	t.test("the guided climb relaxes par, refuses skips, saves and plays a card", function()
		local s = rig()
		s.save.tutorials.obby = nil -- a first climb
		s.obby.step("ana" :: any, "meadow", 1)
		t.expect(
			s.sent[#s.sent].hud.par == ObbyWorld.STEPS * Obby.PAR_STEP * Obby.TUTORIAL_PAR,
			"easier par"
		)
		s.obby.chest("ana" :: any, "meadow")
		s.obby.chest("ana" :: any, "meadow") -- a repeated early chest still records nothing
		t.expect(
			not s.save.tutorials.obby and s.records == 0 and s.sent[#s.sent].card == nil,
			"the chest cannot skip the flag"
		)
		t.expect(not s.tutorial.active("ana" :: any, "obby"), "hidden until re-entry")
		s.obby.step("ana" :: any, "meadow", 1)
		s.obby.step("ana" :: any, "meadow", 2)
		s.obby.chest("ana" :: any, "meadow")
		local last = s.sent[#s.sent]
		t.expect(
			s.save.tutorials.obby == true
				and s.records == 1
				and last.card.stars == last.result.stars,
			"saved card"
		)
	end)
	t.test("fall-out, walking off and dropping each end the session", function()
		local s = rig()
		s.obby.step("ana" :: any, "meadow", 1)
		s.at = roblox.Vector3.new(0, 50 - 20 - ObbySession.RISE - 1, 0) -- under the course floor
		s.obby.tick()
		t.expect(s.attr.ana == nil and s.sent[#s.sent].ended == "fell", "fell out")

		s.obby.step("ana" :: any, "meadow", 1)
		s.at = roblox.Vector3.new(200, 50, 0) -- walked off the island
		s.obby.tick()
		t.expect(s.attr.ana == nil and s.sent[#s.sent].ended == "exit", "walked off")

		s.obby.step("ana" :: any, "meadow", 1)
		s.obby.leave("ana" :: any)
		t.expect(s.attr.ana == nil and s.sent[#s.sent].ended == "dropped", "dropped")
		s.save.tutorials.obby = nil -- an unfinished guided fall hides the overlay until re-entry
		s.obby.step("bo" :: any, "meadow", 1)
		s.at = roblox.Vector3.new(0, 50 - 20 - ObbySession.RISE - 1, 0)
		s.obby.tick()
		t.expect(not s.tutorial.active("bo" :: any, "obby"), "guided fall hides the overlay")
	end)

	t.test("every one of the course's 21 checkpoints counts, not ObbyStage's 10", function()
		local s = rig()
		for k = 1, ObbyWorld.STEPS do
			s.obby.step("ana" :: any, "meadow", k)
		end
		t.expect(s.sent[#s.sent].hud.checkpoint == ObbyWorld.STEPS, "21 of 21")
	end)

	t.test("a fall past a rimmed checkpoint costs the section, not the run", function()
		local s = rig()
		for k = 1, 5 do
			s.obby.step("ana" :: any, "meadow", k)
		end
		s.at = roblox.Vector3.new(0, 36 - Obby.FALL + 1, 0) -- a hop back, not a fall
		s.obby.tick()
		t.expect(s.respawned == nil, "no respawn for a step down")
		s.at = roblox.Vector3.new(0, 36 - Obby.FALL - 1, 0) -- under Step3, the last rim
		s.obby.tick()
		local hud = s.sent[#s.sent].hud
		t.expect(s.respawned == roblox.Vector3.new(0, 36, 0), "back on Step3")
		t.expect(s.attr.ana == "obby" and hud and hud.deaths == 1, "the run stands, one death")
		t.expect(hud.checkpoint == 5 and hud.time == 0, "progress and clock kept")
		s.at = roblox.Vector3.new(0, 5, 0) -- even under the course floor
		s.obby.tick()
		t.expect(s.attr.ana == "obby" and s.sent[#s.sent].hud.deaths == 2, "still respawns")
	end)

	t.test("the pad under the chest never restarts a finished run", function()
		local s = rig()
		s.obby.step("ana" :: any, "meadow", 1)
		s.obby.step("ana" :: any, "meadow", 2)
		s.now += 40
		s.obby.chest("ana" :: any, "meadow")
		local pushes = #s.sent
		s.now += 1
		s.obby.step("ana" :: any, "meadow", ObbyWorld.STEPS) -- the top step, under the chest
		s.obby.step("ana" :: any, "meadow", 2) -- nor any later step once the run is over
		s.obby.tick()
		t.expect(s.attr.ana == nil and #s.sent == pushes, "no new run, no 0:01 hud")
		s.obby.step("ana" :: any, "meadow", 1)
		t.expect(s.attr.ana == "obby" and s.sent[#s.sent].hud.time == 0, "Step1 is the start")
	end)

	t.test("a chest without a run enters and finishes in one touch", function()
		local s = rig()
		s.obby.chest("ana" :: any, "meadow")
		t.expect(s.attr.ana == nil, "entered and left the same touch")
		t.expect(s.sent[#s.sent].ended == "chest", "result still fired")
	end)

	t.test("a Sky Atlas level sets the par and reports the climb (#1756 E3)", function()
		local s = rig()
		s.obby.chest("ana" :: any, "meadow")
		t.expect(s.report == nil, "an ordinary climb reports nothing")
		s.level = { goal = { metric = "time", target = 40 } }
		s.obby.step("ana" :: any, "meadow", 1)
		t.expect(s.sent[#s.sent].hud.par == 40, "the goal's time is the par")
		s.now += 33
		s.obby.chest("ana" :: any, "meadow")
		t.expect(s.report.outcome == "win" and s.report.metrics.time == 33, "the chest's time")
		s.obby.step("ana" :: any, "meadow", 1)
		s.obby.leave("ana" :: any)
		t.expect(s.report.outcome == "lose", "a drop is a loss")
	end)

	t.test("the tick pushes the live clock while a run stands", function()
		local s = rig()
		s.obby.step("ana" :: any, "meadow", 1)
		local pushes = #s.sent
		s.now += 2
		s.obby.tick()
		t.expect(#s.sent == pushes + 1, "one push a tick")
		t.expect(s.sent[#s.sent].hud.time == 102 - 100, "fresh time")
	end)
end
