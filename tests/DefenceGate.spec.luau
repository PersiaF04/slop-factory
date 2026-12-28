-- The run gate (#1611 redesign): joined clears on done / straying / respawn, the result
-- holds RESULT_HOLD seconds after the player's own run ends, and a next run drops it.
local DefenceGate = require("../templates/simulator/src/client/DefenceGate")

return function(t)
	local function setup()
		local now = 0
		local gate = DefenceGate.new({
			clock = function()
				return now
			end,
		})
		return gate, function(t_: number)
			now = t_
		end
	end
	local wave = { phase = "wave", wave = 4 }

	t.test("joined shows; done, straying and respawn clear it; the result only holds", function()
		local gate, setNow = setup()
		t.expect(not gate.visible(), "hidden before the pad prompt fires")
		gate.join()
		t.expect(gate.visible(), "joined shows the strip")
		-- The run ends: the result line holds a beat, then the gate closes.
		gate.sync({ phase = "done" }, true)
		t.expect(gate.visible(), "the result holds after the player's own run")
		setNow(DefenceGate.RESULT_HOLD + 0.1)
		t.expect(not gate.visible(), "the hold lapses and the strip is gone")
		-- Someone else's run finishing holds nothing for a bystander.
		gate.sync({ phase = "done" }, true)
		t.expect(not gate.visible(), "another player's result never shows")
		-- Straying from the island mid-run drops out.
		gate.join()
		gate.sync(wave, true)
		t.expect(gate.visible(), "still in while near the arena")
		gate.sync(wave, false)
		t.expect(not gate.visible(), "walking away clears joined")
		-- Respawning clears both the strip and a held result.
		gate.join()
		gate.sync({ phase = "done" }, true)
		t.expect(gate.visible(), "result held before respawn")
		gate.respawn()
		t.expect(not gate.visible(), "respawn clears the strip and the result")
		-- A next run drops a stale result instead of showing another player's wave.
		gate.join()
		gate.sync({ phase = "done" }, true)
		gate.joined = false -- the hold outlives joined by design
		gate.sync(wave, true)
		t.expect(not gate.visible(), "a new run's wave doesn't ride the old hold")
		-- An unmeasurable sync (no character, no arena yet) never kicks a player out.
		gate.join()
		gate.sync(wave, nil)
		t.expect(gate.visible(), "nil distance keeps the player in")
		gate.sync(nil, nil)
		t.expect(gate.visible(), "a nil state changes nothing")
	end)
end
