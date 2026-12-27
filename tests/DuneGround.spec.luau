-- What the sand does (#1017): a Wurm-Tremor slows a sand-stander to 0.5x for 2 s, never while
-- the Wurm is under; an airborne run adds up until the sand is touched, moving sandGlide past
-- the best run only.
local DuneGround = require("../templates/simulator/src/server/DuneGround")

local function rig()
	local r = { slows = {}, notes = {}, saved = 0 }
	r.ground = DuneGround.new({
		event = { tremor = { slow = 0.5, seconds = 2 } },
		slow = function(_, factor)
			table.insert(r.slows, factor or "restore")
		end,
		notify = function(_, kind)
			table.insert(r.notes, kind)
		end,
		progress = function(_, _, _kind, amount)
			r.saved += amount
		end,
		best = function()
			return r.saved
		end,
	})
	return r
end

local function at(x: number): any
	return { X = x, Y = 50, Z = 0 }
end

return function(t)
	t.test("a tremor slows a sand-stander 0.5x for 2 s while the Wurm is out", function()
		local r = rig()
		r.ground.step("a", {}, at(0), "sand", false, 0)
		t.expect(#r.slows == 0, "the Wurm is under: sand is just sand")
		t.expect(r.ground.step("a", {}, at(0), "sand", true, 1), "slowed")
		t.expect(r.slows[1] == 0.5 and r.notes[1] == "tremor")
		r.ground.step("a", {}, at(0), "sand", true, 2.5)
		t.expect(#r.slows == 1, "one tremor at a time")
		t.expect(not r.ground.step("a", {}, at(0), "air", true, 3), "2 s on: speed back")
		t.expect(r.slows[2] == "restore")
	end)
	t.test("an airborne run adds up; sand ends it; only a new best moves the step", function()
		local r = rig()
		for x = 0, 600, 20 do
			r.ground.step("a", {}, at(x), "air", false, 0, "body")
		end
		t.expect(r.saved == 600, `{r.saved}`)
		r.ground.step("a", {}, at(600), "rock", false, 0, "body") -- a mesa: no reset, no distance
		for x = 610, 710, 20 do
			r.ground.step("a", {}, at(x), "air", false, 0, "body")
		end
		t.expect(r.saved == 700, "the run goes on from the mesa")
		r.ground.step("a", {}, at(700), "sand", false, 0, "body")
		for x = 700, 1000, 20 do
			r.ground.step("a", {}, at(x), "air", false, 0, "body")
		end
		t.expect(r.saved == 700, "a shorter run after the sand moves nothing")
	end)
	t.test("a respawn or a teleport-sized jump adds nothing to the run", function()
		local r = rig()
		for x = 0, 400, 20 do
			r.ground.step("a", {}, at(x), "air", false, 0, "body")
		end
		r.ground.step("a", {}, at(0), "air", false, 0, "new body") -- respawned at the spawn
		r.ground.step("a", {}, at(20), "air", false, 0, "new body")
		t.expect(r.saved == 400, `a new life starts a new run: {r.saved}`)
		r.ground.step("a", {}, at(500), "air", false, 0, "new body")
		t.expect(r.saved == 400, "480 studs in one poll is no glide")
	end)
end
