-- Obby (#1756 O2): session bounds and the hud feed over a zone's Step course — enter on
-- the first step or chest, checkpoints in order, the chest finishes, fall-out, walking
-- off or dropping leaves; every hud number is the server's.
local roblox = require("@lune/roblox")
local Obby = require("../templates/simulator/src/server/Obby")
local ObbySession = require("../templates/simulator/src/server/ObbySession")

local function rig()
	local s = {
		attr = {} :: { [any]: string? },
		sent = {} :: { { any } },
		now = 100.0,
		at = roblox.Vector3.new(0, 50, 0) :: any,
	}
	local course = {}
	function course.GetBoundingBox()
		return roblox.CFrame.new(0, 50, 0), roblox.Vector3.new(60, 40, 60)
	end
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
			return 7
		end,
		atlas = function()
			return s.level
		end,
		report = function(_, run)
			s.report = run
		end,
	})
	s.obby = obby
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
				and last.hud.of == 7
				and last.hud.par == 7 * Obby.PAR_STEP,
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
		s.obby.chest("ana" :: any, "meadow")
		t.expect(s.attr.ana == nil, "left on the chest")
		local last = s.sent[#s.sent]
		t.expect(
			last.hud == nil and last.ended == "chest" and last.result.stars >= 1,
			"the result ride the last push"
		)
		t.expect(last.result.time == 130 - 100, "the run clock")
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
