local GoalRail = require("../packages/framework/src/GoalRail")

return function(t)
	local function goals(list: { { string } }): { GoalRail.Goal }
		local out = {}
		for i, row in list do
			out[i] = { id = `g{i}`, text = row[1], progress = row[2] }
		end
		return out
	end

	t.test("up to three slots, horizon-tagged soonest first", function()
		local rail = GoalRail.step(
			GoalRail.new(),
			goals({
				{ "Earn 10 coins", 0.2 },
				{ "Buy the first upgrade", 0 },
				{ "Reach rebirth", 0 },
				{ "hidden fourth", 0 },
			}),
			0
		)
		t.expect(#rail == 3)
		t.expect(
			rail[1].horizon == "Next" and rail[2].horizon == "Soon" and rail[3].horizon == "Session"
		)
		t.expect(rail[1].text == "Earn 10 coins")
	end)

	t.test("bars ease toward live progress instead of jumping", function()
		local state = GoalRail.new()
		local queue = goals({ { "Earn 10 coins", 0 } })
		GoalRail.step(state, queue, 0)
		queue[1].progress = 0.5
		local fill = GoalRail.step(state, queue, 0.1)[1].fill
		t.expect(fill > 0 and fill < 0.5, `fill {fill} should trail the jump`)
		for _ = 1, 30 do
			fill = GoalRail.step(state, queue, 0.1)[1].fill
		end
		t.expect(fill == 0.5, `fill {fill} should settle on progress`)
	end)

	t.test("a bar past 80% pulses until the goal completes", function()
		local state = GoalRail.new()
		local queue = goals({ { "Earn 10 coins", 0.85 } })
		GoalRail.step(state, queue, 0) -- arrival
		t.expect(GoalRail.step(state, queue, 0.1)[1].effect == "pulse")
		queue[1].progress = 1
		t.expect(GoalRail.step(state, queue, 0.1)[1].effect == "celebrate")
	end)

	t.test("completion celebrates once, then the next goal slides in", function()
		local state = GoalRail.new()
		local queue = goals({ { "Earn 10 coins", 0.9 }, { "Buy the first upgrade", 0.1 } })
		GoalRail.step(state, queue, 0)
		queue[1].progress = 1
		t.expect(GoalRail.step(state, queue, 0.1)[1].effect == "celebrate")
		t.expect(
			GoalRail.step(state, queue, 0.1)[1].effect ~= "celebrate",
			"celebrates exactly once"
		)
		table.remove(queue, 1) -- the completed goal leaves the queue
		local rail = GoalRail.step(state, queue, 0.1)
		t.expect(#rail == 1 and rail[1].text == "Buy the first upgrade")
		t.expect(rail[1].effect == "fill", "the promoted goal is already live, not arriving")
	end)

	t.test("an empty queue still shows a rail", function()
		local rail = GoalRail.step(GoalRail.new(), {}, 0)
		t.expect(#rail == 1 and rail[1].text == GoalRail.TEXT.done)
	end)

	t.test("reduced motion puts the bar on the real progress at once", function()
		local state = GoalRail.new()
		local queue = goals({ { "Earn 10 coins", 0 } })
		GoalRail.step(state, queue, 0)
		queue[1].progress = 0.6
		t.expect(GoalRail.step(state, queue, 0.1, true)[1].fill == 0.6)
	end)

	t.test("endowed progress pre-fills only the first track, within 10-20%", function()
		local state = GoalRail.new(0.15)
		local queue = goals({ { "Earn 10 coins", 0 }, { "Buy the first upgrade", 0 } })
		local rail = GoalRail.step(state, queue, 0)
		t.expect(rail[1].fill == 0.15 and rail[2].fill == 0, `first {rail[1].fill}`)
		queue[1].progress = 1
		t.expect(GoalRail.step(state, queue, 0, true)[1].effect == "celebrate")
		table.remove(queue, 1)
		t.expect(GoalRail.step(state, queue, 0)[1].fill == 0, "the next goal starts unendowed")
		t.expect(GoalRail.new(0.5).endowed == 0.2 and GoalRail.new(0.01).endowed == 0.1)
		t.expect(GoalRail.new().endowed == 0, "off by default")
	end)
end
