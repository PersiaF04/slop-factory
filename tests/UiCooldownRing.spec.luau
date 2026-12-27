-- CooldownRing (#1199): a chalk sweep drains an ability's cooldown. It starts at what is left,
-- runs one Linear tween per half (left first), hides and pops the medallion when ready, a restart
-- cancels the old sweep, and reduced motion holds it still until ready.
local roblox = require("@lune/roblox")
local FakeUi = require("./FakeUi")
local CooldownRing = require("../templates/simulator/src/client/ui/CooldownRing")
local ThumbPad = require("../templates/simulator/src/shared/ThumbPad")
local TrainPower = require("../templates/simulator/src/shared/TrainPower")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(enabled: boolean)
	local rbx, made, instance = FakeUi.world()
	rbx.NumberSequenceKeypoint = roblox.NumberSequenceKeypoint
	rbx.TweenInfo = {
		new = function(time: number, style: any)
			return { Time = time, EasingStyle = style }
		end,
	}
	local log = { tweens = {}, pulses = 0, delays = {} }
	local deps = {
		rbx = rbx,
		theme = Theme,
		ring = TrainPower.ring,
		pad = ThumbPad,
		motion = {
			enabled = function()
				return enabled
			end,
			scale = function(_, name: string)
				log.pulses += if name == "pulse" then 1 else 0
			end,
		},
		tweens = {
			Create = function(_, inst: any, info: any, goal: any)
				local t = { inst = inst, info = info, goal = goal, Completed = FakeUi.signal() }
				function t:Play() end
				function t:Cancel()
					self.cancelled = true
					self.Completed:Fire()
				end
				function t:finish()
					inst.Rotation = goal.Rotation
					self.Completed:Fire()
				end
				table.insert(log.tweens, t)
				return t
			end,
		},
		delay = function(seconds: number, fn: () -> ())
			table.insert(log.delays, { seconds = seconds, fn = fn })
		end,
	}
	local host = instance("Frame")
	local ring = CooldownRing.attach(deps, host)
	local frame = host:FindFirstChild("CooldownRing")
	return ring, frame, log, FakeUi.all(made, "UIGradient")
end

return function(t)
	t.test("a hidden chalk ring of two clipped halves sits on the medallion", function()
		local _, frame, _, halves = rig(true)
		t.expect(frame ~= nil and frame.Visible == false, "hidden until a cooldown")
		t.expect(#halves == 2, "two half sweeps")
		t.expect(halves[1].Parent.Color == roblox.Color3.fromHex(Theme.base.chalk), "chalk band")
	end)

	t.test("a full cooldown drains the left half, then the right, then pops", function()
		local ring, frame, log, halves = rig(true)
		ring.start(2, 2)
		t.expect(frame.Visible and halves[1].Rotation == 180 and halves[2].Rotation == 360, "full")
		t.expect(#log.tweens == 1 and log.tweens[1].inst == halves[2], "the left half first")
		t.expect(log.tweens[1].goal.Rotation == 180 and log.tweens[1].info.Time == 1, "half time")
		log.tweens[1]:finish()
		t.expect(#log.tweens == 2 and log.tweens[2].inst == halves[1], "then the right half")
		t.expect(log.tweens[2].goal.Rotation == 0, "to empty")
		log.tweens[2]:finish()
		t.expect(frame.Visible == false and log.pulses == 1, "ready: hidden and popped")
	end)

	t.test("a part-spent cooldown starts at what is left", function()
		local ring, _, log, halves = rig(true)
		ring.start(5, 20)
		t.expect(halves[1].Rotation == 90 and halves[2].Rotation == 180, "a quarter left")
		t.expect(#log.tweens == 1 and log.tweens[1].info.Time == 5, "the right half's 5 s only")
	end)

	t.test("a restart cancels the old sweep, which never hides the new one", function()
		local ring, frame, log = rig(true)
		ring.start(2, 2)
		ring.start(2, 2)
		t.expect(log.tweens[1].cancelled and #log.tweens == 2, "old cancelled, new running")
		t.expect(frame.Visible and log.pulses == 0, "the cancel never readies it")
		ring.stop()
		t.expect(frame.Visible == false and log.tweens[2].cancelled, "stop hides it")
		ring.start(0, 2)
		t.expect(frame.Visible == false and #log.tweens == 2, "nothing left: stays hidden")
	end)

	t.test("reduced motion holds the ring still until ready", function()
		local ring, frame, log = rig(false)
		ring.start(3, 15)
		t.expect(frame.Visible and #log.tweens == 0, "shown, no sweep")
		t.expect(#log.delays == 1 and math.abs(log.delays[1].seconds - 3) < 1e-9, "ready in 3 s")
		log.delays[1].fn()
		t.expect(frame.Visible == false and log.pulses == 1, "then gone")
	end)
end
