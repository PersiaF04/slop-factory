-- ComboMeter view (#1203) under the Lune roblox fake: hidden until a streak, painted, punched
-- and beating per step, broken by its timer or the server, kept alive by taps at the cap.
local roblox = require("@lune/roblox")
local View = require("../templates/simulator/src/client/ui/ComboMeter")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Theme = require("../templates/simulator/src/shared/Theme")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A fake env: tweens land at once, delays queue until run(), punches and beats are logged.
local function rig(live: boolean, ping: number?)
	local log = { queue = {}, pulse = {}, beats = {}, shakes = {}, leased = 0, released = 0 }
	local function land(inst: any, goal: any)
		for k, v in goal do
			inst[k] = v
		end
	end
	local env = {
		rbx = setmetatable({ TweenInfo = { new = function() end } }, { __index = roblox }),
		motion = {
			enabled = function()
				return live
			end,
			tween = function(inst: any, name: string, goal: any)
				if name == "pulse" then
					table.insert(log.pulse, inst.Scale)
				end
				land(inst, goal)
				if name == "drop" then -- the fall stays in flight until the spec lands it
					local once = function(_, fn: () -> ())
						log.landed = fn
					end
					return { Cancel = function() end, Completed = { Once = once } }
				end
				return nil
			end,
			spring = function(_, onValue: (number) -> ())
				local snap = function(x: number)
					table.insert(log.shakes, x)
					onValue(x)
				end
				return { snap = snap, set = onValue }
			end,
			scaleOf = function(gui: any)
				local s = gui:FindFirstChild("MotionScale") or roblox.Instance.new("UIScale")
				s.Name, s.Parent = "MotionScale", gui
				return s
			end,
		},
		tweens = {
			Create = function(_, inst: any, _, goal: any)
				return {
					Play = function()
						land(inst, goal)
					end,
					Cancel = function() end,
				}
			end,
		},
		fx = {
			lease = function()
				log.leased += 1
				return roblox.Instance.new("ImageLabel")
			end,
			release = function()
				log.released += 1
			end,
		},
		delay = function(time: number, fn: () -> ())
			table.insert(log.queue, { time = time, fn = fn })
		end,
	}
	local meter = View.new(env :: any, {
		theme = Theme,
		rules = ComboMeter,
		max = Rules.COMBO.max,
		window = Rules.COMBO.window,
		phone = true,
		ping = function()
			return ping or 0
		end,
		milestone = function(kind: string)
			table.insert(log.beats, kind)
		end,
	})
	return meter,
		log,
		function() -- run every queued delay, and the delays those queue
			while #log.queue > 0 do
				table.remove(log.queue, 1).fn()
			end
		end
end

return function(t)
	t.test("hidden until a streak; each step paints, punches harder and sounds its beat", function()
		local m, log = rig(true)
		m.set(1)
		t.expect(not m.root.Visible, "combo 1 is no streak")
		for combo = 2, 5 do
			m.set(combo)
		end
		t.expect(m.root.Visible and m.art.times.Text == "x5", "shown with its multiplier")
		local want = roblox.Color3.fromHex(ComboMeter.heat(Theme.base, 5, Rules.COMBO.max))
		t.expect(m.art.disc.BackgroundColor3 == want, "the disc wears the heat")
		t.expect(#log.pulse == 4 and log.pulse[4] > log.pulse[1], "the punch grows")
		t.expect(m.art.disc.MotionScale.Scale == 1, "and settles")
		m.set(Rules.COMBO.max)
		m.set(Rules.COMBO.max)
		t.expect(log.beats[1] == "reward" and log.beats[2] == "wow" and #log.beats == 2, "beats")
		t.expect(#log.pulse == 5, "a hold at the cap does not punch")
	end)

	t.test("the ring drains over the window less ping, then the combo breaks", function()
		local m, log, run = rig(true, 0.1)
		m.set(3)
		t.expect(math.abs(log.queue[1].time - (Rules.COMBO.window - 0.1)) < 1e-9, "the window")
		run()
		log.landed()
		t.expect(not m.root.Visible, "the chit fell")
	end)

	t.test("a newer step or a tap keeps it alive; a server reset breaks it", function()
		local m, log, run = rig(true)
		m.set(2)
		local stale = table.remove(log.queue, 1)
		m.set(3)
		stale.fn()
		t.expect(m.root.Visible, "the older timer never breaks a newer combo")
		table.clear(log.queue)
		m.tapped()
		t.expect(#log.queue == 1, "a tap at the cap restarts the timer")
		m.set(1)
		log.landed()
		t.expect(not m.root.Visible, "the server's reset breaks it")
		table.clear(log.queue)
		m.tapped()
		run()
		t.expect(#log.queue == 0 and not m.root.Visible, "a tap on a broken meter does nothing")
	end)

	t.test("milestones and the cap shake; a break tips it off with pooled flecks", function()
		local m, log, run = rig(true)
		for combo = 2, 5 do
			m.set(combo)
		end
		m.set(Rules.COMBO.max)
		t.expect(#log.shakes == 2 and log.shakes[1] == ComboMeter.SHAKE.kick, "5 and the cap")
		run()
		t.expect(m.root.Visible and log.landed, "the chit is falling")
		t.expect(m.art.chit.Rotation > 0, "tipped off its crooked pin")
		t.expect(log.leased == View.FLECKS and log.released == View.FLECKS, "flecks went back")
		log.landed()
		t.expect(not m.root.Visible, "and gone once it lands")
	end)

	t.test("a combo during the fall puts the chit back on its pin", function()
		local m, log, run = rig(true)
		m.set(2)
		run()
		local landed, leased = log.landed, log.leased
		m.tapped()
		m.set(1)
		t.expect(
			#log.queue == 0 and log.leased == leased,
			"a falling chit neither restarts nor breaks twice"
		)
		m.set(2)
		landed()
		t.expect(m.root.Visible and m.art.chit.Position == m.art.home, "back up")
	end)

	t.test("reduced motion: no punch from above full size, no shake, no flecks", function()
		local m, log, run = rig(false)
		m.set(4)
		m.set(5)
		t.expect(log.pulse[1] == 1 and #log.shakes == 0, "still")
		t.expect(log.beats[1] == "reward", "the beat still sounds")
		run()
		t.expect(not m.root.Visible and log.leased == 0 and not log.landed, "a still break")
	end)
end
