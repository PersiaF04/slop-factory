-- The leaderboards card (#1210) under the Lune roblox library, hand-driven clock and delays.
local roblox = require("@lune/roblox")
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local LeaderPanel = require("../templates/simulator/src/client/ui/LeaderPanel")

local function rig()
	local s = { now = 0, asks = {}, taps = {}, later = {} }
	local env = { rbx = roblox, motion = { press = function() end, scale = function() end } }
	local panel = LeaderPanel.new(env, {
		logic = HubBoards,
		theme = require("../templates/simulator/src/shared/Theme"),
		rows = require("../templates/simulator/src/client/ui/LeaderRows"),
		abbreviate = tostring,
		tap = function(button, fn)
			s.taps[button] = fn
		end,
		ask = function(id)
			table.insert(s.asks, id)
		end,
		now = function()
			return s.now
		end,
		delay = function(_, fn)
			table.insert(s.later, fn)
		end,
	})
	return panel, s
end

local REPLY = {
	board = "topBreeze",
	entries = { { userId = 1, score = 900, rank = 1 }, { userId = 2, score = 40, rank = 2 } },
	friends = { { userId = 2, score = 40, rank = 1 }, { userId = 9, score = 7, rank = 2 } },
	mine = { userId = 9, score = 7, rank = 2 },
	names = { ["1"] = "Ada", ["9"] = "Me" },
}

return function(t)
	t.test("asks only when stale; global rows, then Friends ranks you", function()
		local panel, s = rig()
		panel.open()
		t.expect(#s.asks == 1 and panel.status.Text == HubBoards.TEXT.loading)
		panel.show(REPLY)
		s.now = 10
		panel.open()
		t.expect(#s.asks == 1, "fresh: no ask")
		local rows = panel.rows
		t.expect(rows[1].name.Text == "Ada" and rows[3].name.Text == "Me (You)")
		t.expect(rows[3].rank.Text == "-" and panel.status.Text == HubBoards.TEXT.updates)
		s.taps[panel.scopes.friends]()
		t.expect(rows[2].rank.Text == "#2" and not rows[3].frame.Visible)
		s.now = 40
		panel.open()
		t.expect(#s.asks == 2, "stale: asks again")
	end)
	t.test("bad replies are ignored; another board waits; silence reads resting", function()
		local panel, s = rig()
		panel.show("junk")
		panel.show({ board = "nope" })
		s.taps[panel.tabs.topCombo]()
		panel.show(REPLY) -- topBreeze's reply: cached, not drawn on Best Combo
		t.expect(s.asks[1] == "topCombo" and not panel.rows[1].frame.Visible)
		for _, fn in s.later do
			fn()
		end
		t.expect(panel.status.Text == HubBoards.TEXT.resting)
	end)
end
