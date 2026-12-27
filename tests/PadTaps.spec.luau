-- PadTaps (#1195): gamepad intents log once a session as a funnel top, then each kind throttled
-- per player, and leavers are forgotten.
local PadTaps = require("../templates/simulator/src/server/PadTaps")
local PadNav = require("../templates/simulator/src/shared/PadNav")

local function rig()
	local state = { now = 0, events = {} :: { string } }
	local pads = PadTaps.new({
		analytics = {
			custom = function(player, name: string, value: number)
				table.insert(state.events, `{player}:{name}={value}`)
			end,
		},
		clock = function()
			return state.now
		end,
	})
	return pads, state
end

return function(t)
	t.test("every PadNav event is a kind it logs", function()
		for _, kind in PadNav.EVENTS do
			t.expect(PadTaps.KINDS[kind] == true, kind)
		end
	end)

	t.test("the first intent starts the funnel, then each kind logs", function()
		local pads, state = rig()
		t.expect(pads.tap("p", {}, "open") and pads.tap("p", {}, "back"))
		local got = table.concat(state.events, ",")
		t.expect(got == "p:PadNavStarted=1,p:PadCardOpened=1,p:PadBackClosed=1", got)
	end)

	t.test("throttled per player and kind; unknown kinds and leavers drop", function()
		local pads, state = rig()
		t.expect(pads.tap("p", {}, "open"), "first")
		state.now = PadTaps.COOLDOWN / 2
		t.expect(not pads.tap("p", {}, "open"), "too soon")
		t.expect(pads.tap("p", {}, "back") and pads.tap("q", {}, "open"), "others log")
		state.now = PadTaps.COOLDOWN
		t.expect(pads.tap("p", {}, "open"), "after the cooldown")
		t.expect(not pads.tap("p", {}, "shop"), "not a kind")
		local before = #state.events
		pads.leave("p")
		t.expect(pads.tap("p", {}, "open"), "a rejoin starts fresh")
		t.expect(state.events[before + 1] == "p:PadNavStarted=1", "and starts the funnel again")
	end)
end
