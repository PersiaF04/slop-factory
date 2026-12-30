-- Kite skydiving on the server (#1167): a dive starts only on the jump pad, rings count from the
-- server's own samples, a teleport ends the run unpaid, the flare is graded by the server's
-- height, and the landing pays once and posts to the board.
local fs = require("@lune/fs")
local DiveScore = require("../templates/simulator/src/shared/DiveScore")
local DiveTutor = require("../templates/simulator/src/client/ui/DiveTutor")
local KiteDive = require("../templates/simulator/src/server/KiteDive")
local Skydive = require("../templates/simulator/src/shared/Skydive")
local Tutorials = require("../templates/simulator/src/shared/Tutorials")

local SPEC = {
	from = "peak",
	height = 700,
	drift = 240,
	pad = 12,
	rings = { count = 6, radius = 12 },
	fall = { dive = 80, tuck = 140, glide = 14, steer = 55 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
	pay = { base = 10, ring = 5, miss = 0.25, mult = { perfect = 3, good = 2, late = 1 } },
	cooldown = 15,
	limit = 40,
	board = { size = 5, seconds = 600 },
}
local JUMP, LAND = { x = 2000, y = 235, z = 300 }, { x = 0, y = 100, z = 300 }

local function world()
	local w = { clock = 0, where = {}, sent = {}, paid = {}, boards = 0, attr = {}, left = {} }
	w.dive = KiteDive.new(SPEC, Skydive, DiveScore, {
		jumps = function() -- the main pad and a far site's, its own height (#1756)
			return { JUMP, { x = 0, y = 235, z = -3000, height = 1600 } }
		end,
		land = function()
			return LAND
		end,
		at = function(player)
			return w.where[player]
		end,
		place = function(player, drop)
			w.where[player] = drop
		end,
		now = function()
			return w.clock
		end,
		seed = function()
			return 7
		end,
		gain = function()
			return 2
		end,
		pay = function(player, breeze)
			w.paid[player] = (w.paid[player] or 0) + breeze
		end,
		name = function(player)
			return player
		end,
		send = function(player, kind, payload)
			table.insert(w.sent, { player, kind, payload })
		end,
		broadcast = function()
			w.boards += 1
		end,
		atlas = function()
			return w.level
		end,
		report = function(_, run)
			w.report = run
		end,
		session = { -- shared/MinigameSession's shape, recorded on the world
			enter = function(player, id)
				w.attr[player] = id
			end,
			leave = function(player, id)
				w.attr[player] = nil
				w.left[player] = id -- the guarded leave takes the game's id (#1939)
			end,
		},
	})
	-- Moves `player` to `to` over `seconds`, sampled at 20 Hz on a 60 Hz server frame.
	function w.fly(player, to, seconds)
		local from, frames = w.where[player], math.ceil(seconds * 60)
		for f = 1, frames do
			w.clock += 1 / 60
			if f % 3 == 0 or f == frames then
				local k = f / frames
				w.where[player] = {
					x = from.x + (to.x - from.x) * k,
					y = from.y + (to.y - from.y) * k,
					z = from.z + (to.z - from.z) * k,
				}
			end
			w.dive.step(1 / 60)
		end
	end
	function w.last(kind)
		for i = #w.sent, 1, -1 do
			if w.sent[i][2] == kind then
				return w.sent[i][3]
			end
		end
		return nil
	end
	return w
end

return function(t)
	t.test("a dive starts only beside the jump pad, once, and drops the character", function()
		local w = world()
		w.where.ana = { x = 0, y = 100, z = 0 }
		t.expect(select(2, w.dive.start("ana")) == "not on the jump pad")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("ana") and w.last("start").seed == 7, "started")
		t.expect(w.where.ana.y == 800 and w.where.ana.x == 240, "placed at the drop")
		w.where.cy = { x = 2, y = 238, z = -2998 }
		t.expect(w.dive.start("cy") and w.where.cy.y == 1700, "the nearest site's own drop")
		t.expect(select(2, w.dive.start("ana")) == "already diving")
		t.expect(select(2, w.dive.start("bo")) == "no character")
	end)

	t.test("the session attribute marks the diver until the run ends, cancels or drops", function()
		local w = world()
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("ana") and w.attr.ana == "dive", "the start marks the session")
		w.fly("ana", LAND, 8) -- descend, then rest on the pad
		w.fly("ana", LAND, 1)
		t.expect(not w.attr.ana, "landing clears it")
		-- A cancelled dive clears too.
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.clock += SPEC.cooldown + 1
		t.expect(w.dive.start("ana") and w.attr.ana == "dive", "a second dive marks again")
		w.dive.cancel("ana", "test")
		t.expect(not w.attr.ana, "a cancel clears it")
		-- And so does the player leaving mid-dive.
		w.where.bo = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("bo") and w.attr.bo == "dive")
		w.dive.leave("bo")
		t.expect(not w.attr.bo, "a drop clears it")
	end)

	t.test("a full dive: every ring, a Perfect flare, on the pad, paid once", function()
		local w = world()
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.dive.start("ana")
		local drop = w.where.ana
		w.fly("ana", drop, 1) -- the grace: hanging at the drop
		for _, ring in Skydive.path(SPEC, drop, LAND, 7) do
			w.fly("ana", ring, 1)
		end
		t.expect(w.last("ring") == 6, "all six rings, in the server's samples")
		w.fly("ana", { x = 0, y = 160, z = 300 }, 2)
		t.expect(w.dive.flare("ana") == "perfect" and w.dive.flare("ana") == nil, "once")
		w.fly("ana", { x = 2, y = 103, z = 301 }, 4)
		t.expect(w.paid.ana == nil, "not paid while still gliding in")
		w.fly("ana", { x = 2, y = 103, z = 301 }, 1)
		local done = w.last("end")
		t.expect(done and done.landed and done.rings == 6 and done.grade == "perfect", "landed")
		t.expect(w.paid.ana == (10 + 30) * 3 * 2 and done.breeze == w.paid.ana, "paid")
		t.expect(w.boards == 1 and w.dive.board()[1].score == 1150, "on the board")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(select(2, w.dive.start("ana")) == "cooling down")
		t.expect(w.last("wait") == SPEC.cooldown, "told how long to wait")
		w.clock += SPEC.cooldown
		t.expect(w.dive.start("ana"), "again after the cooldown")
	end)

	t.test(
		"a Sky Atlas dive drops higher and further off, and reports its score (#1756 E3)",
		function()
			local w = world()
			w.level = { seed = 99, difficulty = 5 }
			w.where.ana = { x = 2004, y = 238, z = 300 }
			w.dive.start("ana")
			local hard = KiteDive.level(SPEC, 5)
			t.expect(w.last("start").seed == 99 and w.where.ana.y == LAND.y + hard.height, "higher")
			t.expect(hard.height > SPEC.height and hard.drift > SPEC.drift, "and further off")
			w.fly("ana", w.where.ana, 1)
			w.fly("ana", { x = 2, y = 103, z = 301 }, 9)
			w.fly("ana", { x = 2, y = 103, z = 301 }, 1)
			local done = w.last("end")
			local want = { rings = done.rings, grade = done.grade, landed = done.landed }
			t.expect(w.report and w.report.metrics.score == DiveScore.score(want), "its score")
			w.clock += SPEC.cooldown
			w.where.ana = { x = 2004, y = 238, z = 300 }
			w.dive.start("ana")
			w.dive.cancel("ana", "test")
			t.expect(w.report.outcome == "lose", "a cancelled Atlas dive is a loss")
		end
	)

	t.test("a teleport ends the dive unpaid; a stop off the pad pays the miss rate", function()
		local w = world()
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.dive.start("ana")
		w.fly("ana", w.where.ana, 1)
		w.where.ana = { x = 0, y = 104, z = 300 }
		w.clock += 1 / 60
		w.dive.step(1 / 60)
		t.expect(w.last("end").cancelled == "too fast" and w.paid.ana == nil, "cancelled")
		w.clock += 100
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.dive.start("ana")
		w.fly("ana", w.where.ana, 1)
		w.fly("ana", { x = -300, y = 104, z = -100 }, 14) -- away from every ring
		w.fly("ana", { x = -300, y = 104, z = -100 }, 1)
		local done = w.last("end")
		t.expect(done and not done.landed and done.rings == 0 and done.grade == "late", "out")
		t.expect(w.paid.ana == 10 * 1 * 2 * 0.25, "the miss rate")
	end)

	t.test("a first dive is guided, saved and carded", function()
		local w = world()
		local save = { tutorials = {} }
		local api = Tutorials.new({
			save = function()
				return save
			end,
			push = function(_, p)
				save.step = (p.step or {}).id or save.step
			end,
		})
		w.dive.wire(api)
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("ana"), "the prompt entry locks the guided run")
		w.dive.cancel("ana", "test")
		t.expect(not api.active("ana", "dive"), "a cancel closes the coach")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		t.expect(w.dive.start("ana"), "a fresh attempt locks again")
		local start = w.last("start")
		t.expect(start.seed == Skydive.PRACTICE_SEED, "the easy fixed seed")
		local ring = Skydive.path(SPEC, w.where.ana, LAND, start.seed)[1]
		w.fly("ana", ring, 2)
		w.dive.flare("ana") -- even an early flare lands inside the guided run's longer clock
		w.fly("ana", { x = 2, y = 103, z = 301 }, 45)
		w.fly("ana", { x = 2, y = 103, z = 301 }, 1)
		t.expect(save.tutorials.dive == true, "Tutorials.finish saved the guided run")
		local ended = w.last("end")
		t.expect(ended.score == 450 and ended.tutorial == true, "the card payload's score")
		t.expect(save.step == "land", "a flare before the band still reaches the landing cue")
		t.expect(w.paid.ana ~= nil, "paid")
		local step = { id = "flare", text = "Hold jump to flare before landing" }
		t.expect(DiveTutor.line(step, "touch") == "Tap Open kite before landing")
		t.expect(DiveTutor.line(step, "gamepad") == "Press A or R2 before landing")
		t.expect(DiveTutor.line(step, "keyboard") == "Press Space or F before landing")
	end)

	t.test("the server wires the pad's prompt, the flare intent and a per-frame sample", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local block = string.match(server, "\nif %(Config :: any%)%.dive then\n(.-)\nend\n") or ""
		for _, want in
			{ "prompt.Triggered", 'remote("DiveFlare", {}', "Heartbeat:Connect(dive.step)" }
		do
			t.expect(string.find(block, want, 1, true), want)
		end
		t.expect(not string.find(block, "OnServerEvent", 1, true), "no remote that claims results")
	end)

	t.test("the flare is graded by the height the server sees, once a dive", function()
		local w = world()
		t.expect(w.dive.flare("ana") == nil, "no dive, no flare")
		w.where.ana = { x = 2004, y = 238, z = 300 }
		w.dive.start("ana")
		w.where.ana = { x = 0, y = 160, z = 300 }
		t.expect(w.dive.flare("ana") == "perfect" and w.last("flare") == "perfect", "60 up")
		t.expect(w.dive.flare("ana") == nil, "only once")
		w.dive.cancel("ana", "no character")
		t.expect(w.last("end").cancelled == "no character", "a cancel tells the diver")
		t.expect(w.dive.start("ana") == false, "off the jump pad again")
	end)

	t.test("settle: at rest on the pad, beside it, hovering, below, past the limit", function()
		local on, off = { x = 5, y = 103, z = 302 }, { x = 40, y = 103, z = 300 }
		local still = KiteDive.STILL
		t.expect(KiteDive.settle(SPEC, LAND, on, 0.1, 9) == nil, "still moving")
		t.expect(KiteDive.settle(SPEC, LAND, on, still, 9) == "landed", "at rest on it")
		t.expect(KiteDive.settle(SPEC, LAND, off, still, 9) == "out", "at rest beside it")
		local high = { x = 0, y = 400, z = 300 }
		t.expect(KiteDive.settle(SPEC, LAND, high, still, 9) == "out", "hovering is no landing")
		t.expect(KiteDive.settle(SPEC, LAND, { x = 0, y = 80, z = 0 }, 0, 9) == "out", "below")
		t.expect(KiteDive.settle(SPEC, LAND, high, 0, 41) == "out", "past the limit")
	end)
end
