-- StackTaps (#1206): stack taps log the tile and a server-checked ready Rebirth, throttled per
-- player and tile, and forgotten on leave.
local StackTaps = require("../templates/simulator/src/server/StackTaps")
local ActionStack = require("../templates/simulator/src/shared/ActionStack")

local function rig(affordable: boolean)
	local state = { now = 0, events = {} :: { string } }
	local taps = StackTaps.new({
		analytics = {
			custom = function(_, name: string, value: number)
				table.insert(state.events, `{name}={value}`)
			end,
		},
		order = ActionStack.ORDER,
		clock = function()
			return state.now
		end,
		ready = function(data)
			return affordable and data.saved == true
		end,
		zoneReady = function(data)
			return affordable and data.saved == true
		end,
	})
	return taps, state
end

return function(t)
	t.test("each tile logs its place; a Rebirth the save affords logs ready", function()
		local taps, state = rig(true)
		local data = { saved = true }
		t.expect(taps.tap("p", data, "quests") and taps.tap("p", data, "journey"))
		t.expect(taps.tap("p", data, "rebirth"))
		local got = table.concat(state.events, ",")
		-- Friends heads the column now (Persia, 12-27), so Rebirth is place 2 (pre-release funnel).
		t.expect(
			got
				== "ActionStackOpened=3,ActionStackOpened=4,ActionStackOpened=2,"
					.. "ActionStackRebirthReady=1",
			got
		)
	end)

	t.test("ready comes from the server's save, never the tap", function()
		local taps, state = rig(false)
		taps.tap("p", { saved = true }, "rebirth")
		t.expect(#state.events == 1 and state.events[1] == "ActionStackOpened=2", "no ready")
	end)

	t.test("the zone bar logs its own funnel, ready only from the save, throttled", function()
		local taps, state = rig(true)
		t.expect(taps.tap("p", { saved = true }, StackTaps.BAR), "logged")
		t.expect(not taps.tap("p", { saved = true }, StackTaps.BAR), "too soon")
		local got = table.concat(state.events, ",")
		t.expect(got == "ZoneBarOpened=1,ZoneBarReady=1", got)
		local short, shortState = rig(false)
		short.tap("q", { saved = true }, StackTaps.BAR)
		t.expect(table.concat(shortState.events, ",") == "ZoneBarOpened=1", "not ready, no ready")
	end)

	t.test("throttled per player and tile; unknown tiles and leavers drop", function()
		local taps, state = rig(true)
		local data = {}
		t.expect(taps.tap("p", data, "quests"), "first")
		state.now = StackTaps.COOLDOWN / 2
		t.expect(not taps.tap("p", data, "quests"), "too soon")
		t.expect(taps.tap("p", data, "journey") and taps.tap("q", data, "quests"), "others log")
		state.now = StackTaps.COOLDOWN
		t.expect(taps.tap("p", data, "quests"), "after the cooldown")
		t.expect(not taps.tap("p", data, "shop"), "not a stack tile")
		taps.leave("p")
		t.expect(taps.tap("p", data, "quests"), "a rejoin starts fresh")
	end)
end
