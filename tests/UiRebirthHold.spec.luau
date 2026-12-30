-- RebirthHold (#1756): the rebirth row's hold-to-confirm under the Lune fake — the ring needs
-- the full 1 s hold and resets on release, gated motion lands it whole, and a press short of
-- the cost starts nothing.
local FakeUi = require("./FakeUi")
local Hold = require("../templates/simulator/src/client/ui/RebirthHold")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(live: boolean)
	local rbx, made = FakeUi.world()
	local queue, log = {}, { fired = 0, tweens = {} }
	local env = {
		rbx = rbx,
		motion = {
			enabled = function()
				return live
			end,
		},
		delay = function(s: number, fn: () -> ())
			table.insert(queue, { s = s, fn = fn })
		end,
		tweens = {
			Create = function(_, inst: any, info: any, goal: any)
				local tw = { inst = inst, info = info, goal = goal, cancelled = false }
				tw.Play = function()
					tw.played = true
				end
				tw.Cancel = function()
					tw.cancelled = true
				end
				table.insert(log.tweens, tw)
				return tw
			end,
		},
	}
	local button = rbx.Instance.new("TextButton")
	button.InputBegan, button.InputEnded, button.MouseLeave =
		FakeUi.signal(), FakeUi.signal(), FakeUi.signal()
	local armed = { on = true }
	local hold = Hold.new(env, {
		button = button,
		theme = Theme,
		meter = ComboMeter,
		armed = function()
			return armed.on
		end,
		confirm = function()
			log.fired += 1
		end,
	})
	return {
		hold = hold,
		button = button,
		clock = made[#made],
		rbx = rbx,
		log = log,
		queue = queue,
		armed = armed,
		made = made,
	}
end

return function(t)
	t.test("a 1 s hold fills the ring and fires once; release resets", function()
		local r = rig(true)
		local h = r.hold.ring.halves
		r.hold.down()
		local tw = r.log.tweens[1]
		t.expect(tw.inst == r.clock and tw.goal.Value == 1 and tw.played, "one clock tween")
		t.expect(tw.info.Time == Hold.HOLD, "fills over 1 s")
		r.clock.Changed:Fire(0.5)
		t.expect(h[1].Rotation == 180 and h[2].Rotation == 180, "half the ring drawn")
		t.expect(r.queue[1].s == Hold.HOLD and r.log.fired == 0, "the confirm waits it out")
		r.hold.up() -- release before the second
		t.expect(tw.cancelled and r.clock.Value == 0 and h[1].Rotation == 0, "release resets")
		r.queue[1].fn()
		t.expect(r.log.fired == 0, "the dead confirm never fires")
		r.hold.down()
		r.queue[2].fn()
		t.expect(r.log.fired == 1 and h[2].Rotation == 360, "held a second: fired once")
		r.queue[3].fn()
		t.expect(h[1].Rotation == 0 and r.clock.Value == 0, "the spent ring drains")
		r.armed.on = false -- short of the cost: no hold starts, no intent
		r.hold.down()
		t.expect(#r.log.tweens == 2 and #r.queue == 3 and r.log.fired == 1, "denied is inert")
	end)

	t.test("Lite/reduced lands the whole ring at once, but the hold still takes 1 s", function()
		local r = rig(false)
		r.hold.down()
		local h = r.hold.ring.halves
		t.expect(#r.log.tweens == 0 and h[1].Rotation == 180 and h[2].Rotation == 360, "instant")
		t.expect(r.log.fired == 0 and r.queue[1].s == Hold.HOLD, "the commit still waits")
		r.queue[1].fn()
		t.expect(r.log.fired == 1)
	end)

	t.test("touch, click and a selected A hold; a stray input and MouseLeave release", function()
		local r = rig(true)
		local E = r.rbx.Enum
		local function key(u: any, k: any)
			return { UserInputType = u, KeyCode = k }
		end
		r.button.InputBegan:Fire(key(E.UserInputType.MouseButton2, E.KeyCode.X))
		t.expect(#r.queue == 0, "a stray press starts nothing")
		r.button.InputBegan:Fire(key(E.UserInputType.Touch, E.KeyCode.Unknown))
		t.expect(#r.queue == 1, "a thumb holds")
		r.button.InputEnded:Fire(key(E.UserInputType.Touch, E.KeyCode.Unknown))
		t.expect(r.log.tweens[1].cancelled, "lifting off cancels the fill")
		r.button.InputBegan:Fire(key(E.UserInputType.Gamepad1, E.KeyCode.ButtonA))
		t.expect(#r.queue == 2, "the selected A holds too")
		r.button.MouseLeave:Fire() -- the thumb slides off the row
		t.expect(r.clock.Value == 0 and r.log.fired == 0, "sliding off lets go")
		r.queue[2].fn()
		t.expect(r.log.fired == 0, "the let-go confirm is dead")
	end)

	t.test("init.client wires the row's hold through RebirthMount (#1756)", function()
		local fs = require("@lune/fs")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local mount = fs.readFile("templates/simulator/src/client/ui/RebirthMount.luau")
		t.expect(init:find("rebirthFold.hold(rebirthItem.buy)", 1, true) ~= nil, "the row holds")
		t.expect(mount:find("env.remotes.Rebirth:FireServer()", 1, true) ~= nil, "intent only")
		t.expect(mount:find("Need ", 1, true) ~= nil, "the row's own cue arms it")
	end)
end
