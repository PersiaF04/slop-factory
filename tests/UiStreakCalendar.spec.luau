-- The streak calendar view (#1183) under the Lune roblox fake, with a gated fake motion and a
-- hand-driven 1 Hz clock: the week renders as a timeline, only today's claims, the stamp lands
-- on a claim, and the countdown rolls the next ticket ready for display only.
local roblox = require("@lune/roblox")
local Calendar = require("../templates/simulator/src/client/ui/StreakCalendar")
local TicketArt = require("../templates/simulator/src/client/ui/TicketArt")
local Logic = require("../templates/simulator/src/shared/StreakCalendar")
local Theme = require("../templates/simulator/src/shared/Theme")

local WEEK = { 500, 500, 1000, 1000, 1500, 1500, 2500 }

local function rig()
	local state = { now = 900, taps = {}, claims = 0, pulses = 0, tweens = 0, open = true }
	local motion: any = { press = function() end }
	function motion.scale()
		state.pulses += 1
	end
	function motion.scaleOf(gui)
		local s = gui:FindFirstChild("MotionScale") or roblox.Instance.new("UIScale")
		s.Name, s.Parent = "MotionScale", gui
		return s
	end
	function motion.tween(inst, _, goal)
		state.tweens += 1
		inst.Scale = goal.Scale -- gated: the end state at once
	end
	local calendar = Calendar.new({ rbx = roblox, motion = motion }, {
		logic = Logic,
		art = TicketArt,
		theme = Theme,
		Font = roblox.Font,
		abbreviate = tostring,
		phone = true,
		now = function()
			return state.now
		end,
		shown = function()
			return state.open
		end,
		tap = function(button, fn)
			state.taps[button.Name] = fn
		end,
		claim = function()
			state.claims += 1
		end,
		delay = function(_, fn)
			state.tick = fn
		end,
	})
	return calendar, state
end

return function(t)
	t.test("the week renders as a timeline: ticked, today, the big prize", function()
		local calendar, state = rig()
		t.expect(#calendar.tickets == 0 and calendar.root.Countdown.Text == "", "waits for sync")
		calendar.set({ ready = true, day = 3, rewards = WEEK, nextAt = 0 })
		local tk = calendar.tickets
		t.expect(#tk == 7 and tk[2].stamp.Visible and not tk[3].stamp.Visible)
		t.expect(tk[3].hit.Active and not tk[4].hit.Active and tk[3].foot.Text == "Claim")
		t.expect(tk[7].disc:FindFirstChild("Gift") and tk[5].hit.Parent.Name == "Nodes")
		local fill = calendar.root.Track.Line.Fill.Size.X.Scale
		t.expect(math.abs(fill - 2 / 6) < 1e-6, "the track fills to today (day 3)")
		state.tick()
		t.expect(calendar.root.Countdown.Text == Logic.STRINGS.ready)
	end)

	t.test("only today's ticket asks the server, once a sync, and the stamp lands", function()
		local calendar, state = rig()
		calendar.set({ ready = true, day = 2, rewards = WEEK, nextAt = 0 })
		state.taps.Ticket1()
		state.taps.Ticket2()
		state.taps.Ticket2()
		t.expect(state.claims == 1, `{state.claims} claims`)
		calendar.set({ ready = false, day = 2, rewards = WEEK, nextAt = 1000, freezes = 0 })
		local stamp = calendar.tickets[2].stamp
		t.expect(stamp.Visible and state.tweens == 1 and stamp.MotionScale.Scale == 1)
		t.expect(calendar.root.Header.Status.Text == `{Logic.STRINGS.freezes}: 0`)
		-- The countdown ticks to the next day, then rolls day 3 ready (display only).
		state.tick()
		t.expect(calendar.root.Countdown.Text == `{Logic.STRINGS.nextIn} 00:01:40`)
		state.now = 1000
		state.tick()
		local pulses = state.pulses
		state.tick() -- an even beat while open: a pulse
		state.open = false
		state.tick()
		state.tick() -- closed: none
		t.expect(calendar.tickets[3].hit.Active and state.pulses == pulses + 1, "pulses while open")
	end)
end
