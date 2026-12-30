--!strict
-- Timed pads (#1756 playtest): the first step past rims 4, 5 and 6 blinks — solid ON s,
-- a WARN s fade as the tell, then gone OFF s — each a third of a cycle apart. The climber
-- waits on the rim before it, so a miss costs at most that section. Pure, so specs time it;
-- the server's loop writes a pad only when its state changes.
local ObbyBlink = {}

ObbyBlink.STEPS = { 13, 16, 19 }
ObbyBlink.ON = 2.6 -- solid, the last WARN of it faded
ObbyBlink.WARN = 0.6
ObbyBlink.OFF = 1.2
ObbyBlink.CYCLE = ObbyBlink.ON + ObbyBlink.OFF
ObbyBlink.LOOK = { on = 0, warn = 0.4, off = 0.8 } -- each state's transparency

export type State = "on" | "warn" | "off"

-- Step{k}'s state at server time `t`: an untimed step is always "on".
function ObbyBlink.state(k: number, t: number): State
	local found = table.find(ObbyBlink.STEPS, k)
	if not found then
		return "on"
	end
	local i = found :: number
	local p = (t + i * ObbyBlink.CYCLE / #ObbyBlink.STEPS) % ObbyBlink.CYCLE
	if p < ObbyBlink.ON - ObbyBlink.WARN then
		return "on"
	elseif p < ObbyBlink.ON then
		return "warn"
	end
	return "off"
end

-- Put a pad in `state`: gone means nothing to stand on and no checkpoint touch.
function ObbyBlink.apply(part: any, state: State)
	part.CanCollide, part.CanTouch = state ~= "off", state ~= "off"
	part.Transparency = ObbyBlink.LOOK[state]
end

return table.freeze(ObbyBlink)
