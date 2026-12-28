-- TangleBar (#1827 T3): contract zone/core/marker, tap intents, chips, pips, stun, result.
local FakeUi = require("./FakeUi")
local TangleMatch = require("../templates/simulator/src/shared/TangleMatch")
local TangleBar = require("../templates/simulator/src/client/ui/TangleBar")
local TangleTrack = require("../templates/simulator/src/client/ui/TangleTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(seed: number?)
	local rbx, made = FakeUi.world()
	local taps, delays, clock = {}, {}, { t = 0 }
	local bar = TangleBar.mount({
		rbx = rbx,
		theme = Theme,
		Fit = { apply = function() end },
		slot = {},
		layer = {},
		track = TangleTrack.build,
		delay = function(_t, f)
			table.insert(delays, f)
		end,
		S = TangleMatch,
		seed = seed or 4,
		now = function()
			return clock.t
		end,
		tap = function()
			table.insert(taps, true)
		end,
	})
	local function get(name: string)
		for _, n in made do
			if n.Name == name then
				return n
			end
		end
	end
	return { bar = bar, taps = taps, delays = delays, clock = clock, get = get }
end

return function(t)
	t.test("zone/core/marker come from the contract; taps are intents", function()
		local r = rig(9)
		r.bar.render({ round = 1, me = 0, rival = 0 })
		local z = TangleMatch.ROUND[1].zone
		t.expect(
			math.abs(r.get("Zone").Size.X.Scale - z) < 1e-6
				and math.abs(r.get("Core").Size.X.Scale - z * TangleMatch.CORE) < 1e-6,
			"round 1 zone + core"
		)
		r.bar.render({ round = 3, me = 0, rival = 0 })
		t.expect(math.abs(r.get("Zone").Size.X.Scale - TangleMatch.ROUND[3].zone) < 1e-6, "r3 zone")
		r.clock.t = 0.3
		r.bar.step()
		local want = (TangleMatch.marker(3, 0.3, 9) + 1) / 2
		t.expect(math.abs(r.get("Marker").Position.X.Scale - want) < 1e-6, "marker")
		r.bar.root.Activated:Fire()
		t.expect(#r.taps == 1, "the lower half is the tap zone")
	end)

	t.test("a judged tap pops its chip; the rival's ghost ticks; pips fill", function()
		local r = rig()
		r.bar.render({ round = 1, me = 0, rival = 0 })
		r.bar.tap({ kind = "perfect", pos = 0.02 })
		t.expect(r.get("Pop").Text == "Perfect!" and r.get("Pop").Visible, "perfect chip")
		r.bar.tap({ kind = "miss", pos = 0.5 })
		t.expect(r.get("Pop").Text == "Miss", "miss chip")
		r.bar.rival(-0.4)
		t.expect(r.get("Ghost").Visible, "ghost tick")
		for _, f in r.delays do
			f()
		end
		t.expect(not r.get("Pop").Visible and not r.get("Ghost").Visible, "both fade")
		r.bar.render({ round = 2, me = 2, rival = 1 })
		t.expect(
			r.get("Me2").Visible and r.get("Rival1").Visible and not r.get("Rival2").Visible,
			"pips"
		)
		r.bar.render({ result = { won = true, delta = 18, rating = 1120, me = 2, rival = 1 } })
		t.expect(r.get("Result").Text == "You win 2–1 · +18 · Silk", "result line")
	end)

	t.test("a stun freezes the marker with a crackle, then lets go", function()
		local r = rig(1)
		r.bar.render({ round = 1, me = 0, rival = 0 })
		r.bar.step()
		local held = r.get("Marker").Position.X.Scale
		r.bar.render({ round = 1, me = 0, rival = 0, stun = true })
		r.clock.t = TangleMatch.STUN / 2
		r.bar.step()
		t.expect(math.abs(r.get("Marker").Position.X.Scale - held) < 0.03, "frozen marker")
		r.clock.t = TangleMatch.STUN + 0.1
		r.bar.step()
		local want = (TangleMatch.marker(1, r.clock.t, 1) + 1) / 2
		t.expect(math.abs(r.get("Marker").Position.X.Scale - want) < 1e-4, "sweep resumes")
		r.bar.render(nil)
		t.expect(r.bar.root.Visible == false, "nil hides the bar")
	end)
end
