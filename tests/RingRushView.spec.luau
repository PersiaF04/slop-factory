-- Ring Rush's client view (#1756 G3, #1815) under a fake clock and FakeUi's real rbx: a
-- course draws at most RingBodies.LIVE pooled ring bodies, the next ring is bright and
-- the one after dimmer, swaying rings follow RingCourse.at on the game clock, a root
-- inside a ring fires claim(i) once, skipped rings flash red once then park, and a nil
-- or result render parks everything.
local FakeUi = require("./FakeUi")
local RingCourse = require("../templates/simulator/src/shared/RingCourse")
local RingBodies = require("../templates/simulator/src/client/RingBodies")
local RingRushView = require("../templates/simulator/src/client/RingRushView")

local function ring(x: number, y: number, z: number, r: number): any
	return { x = x, y = y, z = z, r = r }
end

local function rig(opts: { root: { number }?, rings: { any } })
	local rbx, made = FakeUi.world()
	local moves, claimed, clock = {}, {}, { t = 0 }
	local par = FakeUi.signal() -- any table will do: models only need somewhere to Parent
	local view = RingRushView.mount({
		rbx = rbx,
		S = {
			course = function()
				return { rings = opts.rings }
			end,
			at = RingCourse.at,
			through = RingCourse.through,
		},
		bodies = RingBodies,
		parent = par,
		start = function()
			return rbx.CFrame.new(0, 0, 0)
		end,
		now = function()
			return clock.t
		end,
		where = function()
			return opts.root
		end,
		claim = function(i)
			table.insert(claimed, i)
		end,
		bulkMove = function(parts, cframes)
			for k, p in parts do
				moves[p] = cframes[k]
			end
		end,
	})
	return {
		view = view,
		moves = moves,
		claimed = claimed,
		clock = clock,
		bodies = function()
			return FakeUi.all(made, "Model")
		end,
		rbx = rbx,
	}
end

return function(t)
	t.test(
		"a course draws at most LIVE rings; next is bright, next+1 dimmer, rest faint",
		function()
			local rings = {}
			for i = 1, 25 do
				rings[i] = ring(0, 40, i * 38, 8)
			end
			local r = rig({ rings = rings })
			r.view.render({ id = "ring", phase = "intro", seed = 1, difficulty = 1 })
			r.view.step()
			t.expect(r.view.live() == RingBodies.LIVE, "the pool caps at 20")
			local m = r.bodies() -- leased in ring order: model i draws ring i
			t.expect(#m == RingBodies.LIVE, "one model per live ring")
			t.expect(
				m[1]:GetChildren()[1].Color == r.rbx.Color3.fromHex(RingBodies.COLORS.next),
				"next is bright"
			)
			t.expect(
				m[2]:GetChildren()[1].Color == r.rbx.Color3.fromHex(RingBodies.COLORS.after),
				"the one after is dimmer"
			)
			t.expect(
				m[3]:GetChildren()[1].Color == r.rbx.Color3.fromHex(RingBodies.COLORS.far),
				"the rest are faint"
			)
		end
	)

	t.test("a swaying ring follows RingCourse.at on the game clock", function()
		local rings = { ring(0, 40, 38, 8) }
		rings[1].sway, rings[1].period = 5, 2
		local r = rig({ rings = rings })
		r.view.render({ id = "ring", phase = "play", seed = 1 })
		r.view.step()
		local disc = r.bodies()[1]:FindFirstChild("Inner") -- the flat inner disc
		local x0 = r.moves[disc].X -- t=0: sway offset is sin(0) = 0
		r.clock.t = 0.5 -- quarter of a 2 s period: sway at its +5 peak
		r.view.step()
		t.expect(math.abs(r.moves[disc].X - x0) > 0.5, "the ring sways on the clock")
	end)

	t.test("a root inside a ring claims it once and parks it", function()
		local r = rig({ rings = { ring(0, 40, 38, 8), ring(0, 40, 76, 8) }, root = { 0, 40, 38 } })
		r.view.render({ id = "ring", phase = "play", seed = 1 })
		r.view.step()
		r.view.step()
		t.expect(#r.claimed == 1 and r.claimed[1] == 1, "claimed exactly once")
		t.expect(r.view.live() == 1, "the claimed ring is parked")
		local p = r.bodies()[1]:GetChildren()[1]
		t.expect(r.moves[p].Z == 76, "its freed body is reused for ring 2")
	end)

	t.test("a skipped ring flashes red once, then parks", function()
		local rings = { ring(0, 40, 38, 8), ring(0, 40, 76, 8), ring(0, 40, 114, 8) }
		local r = rig({ rings = rings })
		r.view.render({ id = "ring", phase = "play", seed = 1 })
		r.view.step()
		r.view.render({
			id = "ring",
			phase = "play",
			hud = { ring = 3, of = 3, left = 8, combo = 0, perfect = 0 },
		})
		r.view.step()
		t.expect(r.view.live() == 3, "rings 1-2 flash, ring 3 is next")
		r.clock.t = 1 -- past FLASH: the skipped rings park
		r.view.step()
		t.expect(r.view.live() == 1, "the flash is over")
	end)

	t.test("render(nil) or a result sync parks every ring", function()
		local r = rig({ rings = { ring(0, 40, 38, 8), ring(0, 40, 76, 8) } })
		r.view.render({ id = "ring", phase = "play", seed = 1 })
		r.view.step()
		t.expect(r.view.live() == 2, "both drawn")
		r.view.render({ id = "ring", phase = "result" })
		t.expect(r.view.live() == 0, "result parks")
		r.view.render({ id = "ring", phase = "play", seed = 1 })
		r.view.step()
		r.view.render(nil)
		t.expect(r.view.live() == 0, "nil parks it too")
	end)
end
