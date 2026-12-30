-- MinigameHub (#1756 C5): one session server sets the attribute, pushes sync and result,
-- records the save, pays, raises the weekly board and routes Again / Leave.
local MinigameHub = require("../templates/simulator/src/server/MinigameHub")
local MinigameSession = require("../templates/simulator/src/shared/MinigameSession")
local MinigameStats = require("../templates/simulator/src/shared/MinigameStats")

local function player(userId: number)
	local attrs = {}
	return {
		UserId = userId,
		GetAttribute = function(_, k)
			return attrs[k]
		end,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
	}
end

return function(t)
	t.test("a run enters, then finishes with stats, pay and board", function()
		local pushes, paid, raised = {}, {}, {}
		local save = { minigames = {} }
		local hub = MinigameHub.new({
			session = MinigameSession,
			stats = MinigameStats,
			data = function()
				return save
			end,
			push = function(_, kind, payload)
				table.insert(pushes, { kind, payload })
			end,
			pay = function(_, _, reward)
				table.insert(paid, reward)
			end,
			board = function(id, week)
				return {
					raise = function(userId, score)
						table.insert(raised, { id, week, userId, score })
					end,
				}
			end,
			now = function()
				return 1000000
			end,
		})
		hub.register("rings", { stars = { 10, 20, 30 }, card = true })
		local p = player(7)
		t.expect(hub.begin(p, "rings"), "joins")
		t.expect(
			MinigameSession.active(p) == "rings" and pushes[1][2].phase == "intro",
			"attribute + intro sync"
		)
		t.expect(not hub.begin(p, "dive"), "one session at a time")
		hub.phase(p, "rings", "play", { left = 30 })
		t.expect(pushes[2][2].phase == "play" and pushes[2][2].left == 30, "phase rides its extras")
		local result = hub.finish(
			p,
			"rings",
			{ score = 25, outcome = "win", rewards = { { currency = "Breeze", amount = 50 } } }
		)
		t.expect(result and result.stars == 2 and result.newBest, "two stars, a first best")
		t.expect(result.card == true, "the shared card only when the game opts in")
		t.expect(save.minigames.rings.plays == 1, "the save records the run")
		t.expect(#paid == 1 and paid[1].amount == 50, "the reward pays")
		t.expect(
			raised[1][1] == "rings" and raised[1][3] == 7 and raised[1][4] == 25,
			"the weekly board rises"
		)
		t.expect(raised[1][2] == MinigameStats.week(1000000), "on this week's board")
		t.expect(pushes[#pushes][1] == "result", "the card gets the result")
		-- The finish listener (the Sky Atlas, #1756 E2) sees the run and rides the card.
		local heard
		hub.onFinish(function(who, id, run)
			heard = { who, id, run.metrics.time }
			return { stars = 3 }
		end)
		hub.begin(p, "rings")
		hub.finish(p, "rings", { score = 9, metrics = { time = 41 } })
		t.expect(heard[1] == p and heard[2] == "rings" and heard[3] == 41, "the run")
		t.expect(pushes[#pushes][2].atlas.stars == 3, "its answer is on the result")
	end)
	t.test("a game outside the hub reads its Atlas level and reports to the listener", function()
		local hub = MinigameHub.new({
			session = MinigameSession,
			stats = MinigameStats,
			data = function()
				return { minigames = {} }
			end,
			push = function() end,
			now = function()
				return 0
			end,
		})
		local p = { UserId = 3 }
		t.expect(hub.params(p, "obby") == nil and hub.report(p, "obby", {}) == nil, "unwired")
		local heard
		hub.onFinish(function(who, id, run)
			heard = { who, id, run.metrics.time }
			return { stars = 1 }
		end, function(who, id)
			return if who == p and id == "obby" then { goal = { target = 60 } } else nil
		end)
		t.expect(hub.params(p, "obby").goal.target == 60, "the pending level's params")
		t.expect(hub.params(p, "gust") == nil, "only that game's")
		local answer = hub.report(p, "obby", { score = 0, metrics = { time = 52 } })
		t.expect(answer.stars == 1 and heard[2] == "obby" and heard[3] == 52, "the run reaches it")
	end)
	t.test(
		"the result card's Again restarts through the game and Leave clears the session",
		function()
			local pushes, again, left, exits = {}, 0, 0, 0
			local hub = MinigameHub.new({
				session = MinigameSession,
				stats = MinigameStats,
				data = function()
					return { minigames = {} }
				end,
				push = function(_, kind, payload)
					table.insert(pushes, { kind, payload })
				end,
				now = function()
					return 0
				end,
				exit = function()
					exits += 1
				end,
			})
			hub.register("rings", {
				again = function()
					again += 1
				end,
				leave = function()
					left += 1
				end,
			})
			local p = player(3)
			hub.begin(p, "rings")
			hub.intent(p, "leave")
			t.expect(MinigameSession.active(p) == "rings", "Leave only from the result card")
			hub.finish(p, "rings", { score = 5 })
			hub.intent(p, "again")
			t.expect(again == 1 and hub.current(p) == "intro", "Again restarts through the game")
			-- game() names the session's game, so one game's checks skip another's players
			-- (Starfall's fall rescue was pulling racers out of the race, 12-29).
			t.expect(hub.game(p) == "rings", "the session's game id")
			hub.finish(p, "rings", { score = 6 })
			hub.intent(p, "leave")
			t.expect(
				MinigameSession.active(p) == nil and left == 1 and exits == 1,
				"Leave clears and tells the game"
			)
			t.expect(pushes[#pushes][2].phase == "closed", "the client hears closed")
			t.expect(hub.finish(p, "rings", { score = 99 }) == nil, "no result outside a session")
		end
	)
end
