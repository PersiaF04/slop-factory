-- WorldFx (#1569): the server's tagged world emitters follow the client's Motion gate and the
-- low-end frame rate, cleared when they go off, and ones that stream in later match.
local WorldFx = require("../templates/simulator/src/client/WorldFx")

local function emitter(): any
	local e = { Enabled = true, cleared = 0 }
	function e.IsA(_, class: string)
		return class == "ParticleEmitter"
	end
	function e.Clear(self)
		self.cleared += 1
	end
	return e
end

local function rig()
	local tagged, added, steps = { emitter(), emitter() }, {}, {}
	local tags = {
		GetTagged = function(_, tag: string)
			assert(tag == WorldFx.TAG, "queried the WorldFx tag")
			return tagged
		end,
		GetInstanceAddedSignal = function(_, tag: string)
			assert(tag == WorldFx.TAG, "queried the WorldFx tag")
			return {
				Connect = function(_, fn)
					table.insert(added, fn)
				end,
			}
		end,
	}
	local step = {
		Connect = function(_, fn)
			table.insert(steps, fn)
		end,
	}
	local state = { motion = true, fps = 60 }
	local motion = {
		enabled = function()
			return state.motion
		end,
	}
	local Device = {
		smoothFps = function(_, dt: number)
			return 1 / dt
		end,
		read = function(fps: number)
			return { lowEnd = fps < 30 }
		end,
	}
	local isOn = WorldFx.mount(motion, Device, tags, step)
	local function run(seconds: number, dt: number?)
		for _ = 1, math.ceil(seconds / (dt or 1 / 60)) do
			steps[1](dt or 1 / 60)
		end
	end
	return { tagged = tagged, added = added, state = state, run = run, isOn = isOn }
end

return function(t)
	t.test("Lite or reduced motion turns the world's spray off and clears it", function()
		local r = rig()
		r.run(1)
		t.expect(r.isOn() and r.tagged[1].Enabled and r.tagged[1].cleared == 0, "on at rest")
		r.state.motion = false
		r.run(WorldFx.EVERY + 0.05)
		t.expect(not r.isOn(), "the gate is read within a check")
		for _, e in r.tagged do
			t.expect(not e.Enabled and e.cleared == 1, "off and cleared")
		end
		r.state.motion = true
		r.run(WorldFx.EVERY + 0.05)
		t.expect(r.tagged[2].Enabled and r.tagged[2].cleared == 1, "back on, not cleared again")
	end)

	t.test("a low frame rate turns it off as well", function()
		local r = rig()
		r.run(1, 1 / 20)
		t.expect(not r.isOn() and not r.tagged[1].Enabled, "20 FPS is low end")
	end)

	t.test("emitters that stream in later take the current state", function()
		local r = rig()
		r.state.motion = false
		r.run(1)
		local late = emitter()
		r.added[1](late)
		t.expect(not late.Enabled and late.cleared == 1, "a late emitter starts off")
		r.added[1]({
			IsA = function()
				return false
			end,
		}) -- a tagged non-emitter is left alone
	end)

	-- #1569: a tagged light, post-effect or cloud layer switches its Enabled with the same
	-- gate — no Clear, only emitters hold a backlog.
	t.test("a tagged light follows the same gate", function()
		local r = rig()
		local lamp = { Enabled = true }
		function lamp.IsA(_, class: string)
			return class == "Light"
		end
		table.insert(r.tagged, lamp)
		r.state.motion = false
		r.run(WorldFx.EVERY + 0.05)
		t.expect(not lamp.Enabled, "Lite switches a tagged light off")
		r.state.motion = true
		r.run(WorldFx.EVERY + 0.05)
		t.expect(lamp.Enabled, "and back on when the gate lifts")
	end)
end
