-- The hub leaderboards' server half (#1210) on fake stores: Breeze and streaks count into the
-- save, only grown scores are written (a later one is a logged best), and leaving writes;
-- friends and names are cached, and a failing service retries, then fails quiet.
local HubBoards = require("../templates/simulator/src/shared/HubBoards")
local HubLeaderboards = require("../templates/simulator/src/server/HubLeaderboards")
local Leaderboards = require("../packages/framework/src/Leaderboards")

local function rig(fail: boolean?)
	local state = { writes = 0, events = {}, saves = {}, stores = {}, lookups = 0, waits = 0 }
	local clock = 0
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
		friendsOf = function()
			assert(not fail, "HTTP 500")
			return table.create(30, 4)
		end,
		infos = function(ids)
			state.lookups += 1
			assert(not fail, "HTTP 500")
			local out = {}
			for _, id in ids do
				table.insert(out, { Id = id, DisplayName = `P{id}` })
			end
			return out
		end,
		now = function()
			return clock
		end,
		wait = function(seconds)
			state.waits += 1
			clock += seconds
		end,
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
	t.test("friends are fetched once and capped; names are batched and cached", function()
		local hub, state = rig()
		local player = { UserId = 1, Parent = true }
		hub.join(player)
		t.expect(#hub.serve.friendsOf(player) == 20, "capped at FRIENDS")
		local names = hub.names({ 4, 5 })
		t.expect(names["4"] == "P4" and state.lookups == 1)
		t.expect(hub.names({ 4, 5 })["5"] == "P5" and state.lookups == 1, "cached")
		hub.serve.onRequest(player, "topCombo")
		t.expect(state.events[1].name == "LeaderboardViewed" and state.events[1].value == 3)
		hub.leave(player)
		t.expect(#hub.serve.friendsOf(player) == 0, "freed on leave")
	end)
	t.test("a failing service retries, then fails quiet", function()
		local hub, state = rig(true)
		local player = { UserId = 1, Parent = true }
		hub.join(player)
		t.expect(#hub.serve.friendsOf(player) == 0 and state.waits == 2)
		t.expect(next(hub.names({ 9 })) == nil and state.lookups == 3)
		t.expect(next(hub.names({ 9 })) == nil and state.lookups == 3, "quiet after a failure")
	end)
end
