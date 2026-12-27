-- The Goals board (#1178): ready cards first, finished goals stamped once and capped.
local GoalBoard = require("../templates/simulator/src/shared/GoalBoard")

local function goal(id: string, progress: number, text: string?)
	return { id = id, text = text or id, progress = progress }
end

return function(t)
	t.test("ready cards sort first, then the queue in order, then this session's stamps", function()
		local board = GoalBoard.new()
		local queue = {
			goal("upgrade:2", 0.4),
			goal("egg:3", 1),
			goal("zone:sky", 0.2),
			goal("rebirth:0", 1.3),
		}
		GoalBoard.track(board, queue)
		local cards = GoalBoard.cards(board, queue)
		local order = {}
		for i, card in cards do
			order[i] = `{card.kind}:{card.state}`
		end
		t.expect(
			table.concat(order, ",") == "egg:ready,rebirth:ready,upgrade:open,zone:open",
			table.concat(order, ",")
		)
		t.expect(cards[2].fill == 1, "a bar never runs past full")
		t.expect(GoalBoard.cards(board, {})[1] == nil, "no queue and no stamps: no cards")
	end)

	t.test("a goal that leaves the queue full is stamped; one that just vanishes is not", function()
		local board = GoalBoard.new()
		GoalBoard.track(board, { goal("upgrade:2", 1, "Lv 3"), goal("egg:3", 0.5, "Egg") })
		GoalBoard.track(board, { goal("upgrade:3", 0.1, "Lv 4") }) -- bought Lv 3; the egg slot went
		local cards = GoalBoard.cards(board, { goal("upgrade:3", 0.1, "Lv 4") })
		t.expect(
			#cards == 2 and cards[2].state == "done" and cards[2].text == "Lv 3",
			"Lv 3 stamped"
		)
		t.expect(cards[2].kind == "upgrade" and cards[2].fill == 1, "a stamp reads full")
		GoalBoard.track(board, { goal("upgrade:5", 1, "Lv 6") })
		GoalBoard.track(board, { goal("upgrade:0", 1, "Lv 1") }) -- a rebirth reset, not a buy
		t.expect(#board.done == 1, "a counted goal stepping back is not stamped")
	end)

	t.test("a repeated goal moves its stamp up, and the stamps stay capped", function()
		local board = GoalBoard.new()
		local texts = { "Egg", "Lv 1", "Egg", "Lv 2", "Lv 3" }
		for i, text in texts do
			GoalBoard.track(board, { goal(`g:{i}`, 1, text) })
		end
		GoalBoard.track(board, {})
		local done = {}
		for i, card in board.done do
			done[i] = card.text
		end
		t.expect(table.concat(done, ",") == "Lv 3,Lv 2,Egg", table.concat(done, ","))
		t.expect(#board.done == GoalBoard.MAX_DONE, "capped")
	end)

	t.test("an egg is stamped on the server's hatch count, not when a gift moves it on", function()
		local board = GoalBoard.new()
		GoalBoard.track(board, { goal("egg:5", 1, "Egg") })
		GoalBoard.track(board, { goal("egg:6", 1, "Egg") }, {}) -- a streak gift
		t.expect(#board.done == 0, "a gift critter is not a hatch")
		GoalBoard.track(board, { goal("egg:7", 1, "Cliff Egg") }, { egg = "Egg" }) -- Auto Hatch
		t.expect(#board.done == 1 and board.done[1].kind == "egg", "a reported hatch stamps")
		t.expect(board.done[1].text == "Egg", "the egg that hatched, not the one shown")
	end)

	t.test("finding the last critter stamps the collection at its full count", function()
		local board = GoalBoard.new()
		GoalBoard.track(board, { goal("index", 19 / 20, "Find every pet: 19/20") })
		GoalBoard.track(board, {})
		t.expect(#board.done == 1 and board.done[1].text == "Find every pet: 20/20", "stamped full")
	end)

	t.test("kinds read from the id, and unknown ones fall back to the index", function()
		t.expect(GoalBoard.kind("zone:dune") == "zone" and GoalBoard.kind("index") == "index")
		t.expect(GoalBoard.kind("mystery:1") == "index" and GoalBoard.kind("") == "index")
		for _, kind in { "upgrade", "egg", "zone" } do
			t.expect(GoalBoard.OPENS[kind] == "shop", `{kind} opens the shop`)
		end
		t.expect(GoalBoard.OPENS.rebirth == "rebirth" and GoalBoard.OPENS.index == nil)
	end)
end
