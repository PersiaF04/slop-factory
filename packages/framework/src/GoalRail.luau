--!strict
-- The goal rail (#295 part 17): an always-visible stack of the 30-second, 5-minute and
-- session goals. Pure view maths a client binds to frames: bars ease toward live
-- progress, pulse past 80%, celebrate once on completion and the queue slides up at
-- once, so the rail never shows an empty slot.

export type Goal = { id: string, text: string, progress: number } -- progress 0..1
export type Slot = { text: string, horizon: string, fill: number, effect: string }
export type State = { shown: { [string]: number }, celebrated: { [string]: boolean } }

local GoalRail = {}

GoalRail.MAX_SLOTS = 3
GoalRail.PULSE_AT = 0.8 -- a bar past this pulses until its goal completes
GoalRail.EASE_PER_SECOND = 4 -- how fast a bar approaches live progress
GoalRail.SNAP_AT = 0.01 -- closer than this, the bar rests on the real progress

-- Slot badges and the all-done line, translated through the string table.
GoalRail.TEXT = {
	horizons = { "Next", "Soon", "Session" },
	done = "Goals complete — keep going!",
}

function GoalRail.new(): State
	return { shown = {}, celebrated = {} }
end

-- The rail for the live goal queue (soonest first), `dt` seconds since the last step.
function GoalRail.step(state: State, goals: { Goal }, dt: number): { Slot }
	local slots, seen = {}, {}
	for i, goal in goals do
		if i > GoalRail.MAX_SLOTS then
			break
		end
		seen[goal.id] = true
		local target = math.clamp(goal.progress, 0, 1)
		local previous = state.shown[goal.id]
		local arrived = previous == nil
		-- A goal slides in at its real progress; afterwards its bar eases toward it.
		local fill = if arrived
			then target
			else previous + (target - previous) * math.min(1, dt * GoalRail.EASE_PER_SECOND)
		if math.abs(target - fill) < GoalRail.SNAP_AT then
			fill = target
		end
		state.shown[goal.id] = fill
		local effect = "fill"
		if target >= 1 and not state.celebrated[goal.id] then
			state.celebrated[goal.id] = true
			effect = "celebrate"
		elseif arrived then
			effect = "arrive"
		elseif target >= GoalRail.PULSE_AT then
			effect = "pulse"
		end
		slots[i] =
			{ text = goal.text, horizon = GoalRail.TEXT.horizons[i], fill = fill, effect = effect }
	end
	-- Goals that left the queue free their slot at once for the next one in line.
	for id in state.shown do
		if not seen[id] then
			state.shown[id] = nil
		end
	end
	if #slots == 0 then
		slots[1] = {
			text = GoalRail.TEXT.done,
			horizon = GoalRail.TEXT.horizons[1],
			fill = 1,
			effect = "fill",
		}
	end
	return slots
end

return GoalRail
