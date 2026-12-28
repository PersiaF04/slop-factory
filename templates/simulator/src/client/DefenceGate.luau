--!strict
-- The Critter Defence run gate (#1611 redesign): whether the HUD shows for this player.
-- `joined` is set when the pad's prompt fires and cleared three ways — the run ends (phase
-- "done"; the result line still holds for RESULT_HOLD seconds), the player walks too far
-- from the arena (checked per DefenceSync tick), or they respawn. Syncs reach every client,
-- so a stale `joined` painted someone else's run — and a finished run's result — on the
-- screens of players who were elsewhere.
local DefenceGate = {}

DefenceGate.RESULT_HOLD = 5 -- seconds the result line stays after the run ends

function DefenceGate.new(d: { clock: () -> number })
	local gate = { joined = false, hold = 0 }
	function gate.join()
		gate.joined = true
	end
	function gate.respawn()
		gate.joined, gate.hold = false, 0
	end
	-- `near` is nil when the arena or the character can't be measured: never a reason to leave.
	function gate.sync(state: any, near: boolean?)
		if not state then
			return
		end
		if state.phase == "done" then
			if gate.joined then
				gate.hold = d.clock() + DefenceGate.RESULT_HOLD
			end
			gate.joined = false
		else
			if near == false then
				gate.joined = false
			end
			if not gate.joined then
				gate.hold = 0 -- a new run started: the last result stops holding
			end
		end
	end
	function gate.visible(): boolean
		return gate.joined or d.clock() < gate.hold
	end
	return gate
end

return DefenceGate
