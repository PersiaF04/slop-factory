-- The hub leaderboards' server half (#1210) on fake stores: Breeze and streaks count into the
-- save, only grown scores are written (a later one is a logged best), and leaving writes.
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local HubLeaderboards = require("../templates/simulator/src/server/HubLeaderboards")
local Leaderboards = require("../packages/framework/src/Leaderboards")

local function rig()
	local state = { writes = 0, events = {}, saves = {}, stores = {} }
	local function open(id)
		local data = {}
		state.stores[id] = data
		return {
			UpdateAsync = function(_, key, transform)
				state.writes += 1
				data[key] = transform(data[key]) or data[key]
			end,
		}
	end
	local hub = HubLeaderboards.new({
		logic = HubBoards,
		Leaderboards = Leaderboards,
		open = open,
		existing = {},
		currency = "Breeze",
		window = 1.5,
		data = function(player)
			return state.saves[player]
		end,
		analytics = {
			custom = function(_, name, value)
				table.insert(state.events, { name = name, value = value })
			end,
		},
		now = os.clock,
	})
	return hub, state
end

return function(t)
	t.test("gains and tap streaks count into the save", function()
		local hub, state = rig()
		local player = { UserId = 1, Parent = true }
		local data = {}
		state.saves[player] = data
		hub.earned(player, 140, { currency = "Breeze", amount = 40 })
		hub.earned(player, 100, { currency = "Breeze", amount = -40 })
		hub.earned(player, 150, { currency = "Breeze", amount = 50 })
		t.expect(data.breezeEarned == 190, "seeded from the balance before the first gain")
		for _, at in { 1, 2, 3, 9, 10 } do
			hub.tapped(player, data, at)
		end
		t.expect(data.bestCombo == 3, "a gap restarts the streak; the best stays")
	end)
	t.test("only grown scores are written; a later write is a logged best", function()
		local hub, state = rig()
		local player = { UserId = 1, Parent = true }
		state.saves[player] = { breezeEarned = 10, rebirths = 0, bestCombo = 2 }
		hub.flush(player)
		t.expect(state.writes == 2 and #state.events == 0, "the join write is no new best")
		hub.flush(player)
		t.expect(state.writes == 2, "nothing grew")
		state.saves[player].bestCombo = 5
		hub.pass({ player })
		t.expect(state.writes == 3 and state.events[1].name == "LeaderboardBest")
		t.expect(state.stores.topCombo["1"] == 5 and hub.boards.topRebirths ~= nil)
		state.saves[player].rebirths = 1
		hub.leave(player)
		t.expect(state.writes == 4 and #state.events == 2, "leaving writes what grew")
		state.saves[player].rebirths = 2
		hub.flush(player)
		t.expect(
			state.writes == 7 and #state.events == 2,
			"state freed: the next write is a join write again"
		)
	end)
end
