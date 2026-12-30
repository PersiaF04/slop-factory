--!strict
-- The first-session funnel (#1756): Joined -> Trained -> Hatched -> Minigame -> Rebirth,
-- each logged at most once ever per save. `data.funnel` marks the steps already fired, so a
-- rejoin doesn't re-fire one. Every call site is server-side where the action lands (the
-- Train pay, a successful hatch, a minigame session's mark, the Rebirth remote), never a
-- client's "I did it".
local Funnel = {}

-- In funnel order: the index is the event's value. Every name is a documented custom event
-- (tests/Funnel.spec keeps the lists in step; Analytics.custom asserts the same).
Funnel.STEPS = table.freeze({
	"FunnelJoined",
	"FunnelTrained",
	"FunnelHatched",
	"FunnelMinigame",
	"FunnelRebirth",
})

-- Logs `name` against `player` unless the save's funnel already shows it, then marks it so a
-- later call this session or the next is a no-op. `send` is the framework Analytics.
-- Returns true when this call fired.
function Funnel.step(send: any, player: any, data: any, name: string): boolean
	local step = table.find(Funnel.STEPS, name)
	assert(step, `unknown funnel step {name}`)
	data.funnel = if type(data.funnel) == "table" then data.funnel else {}
	if data.funnel[name] then
		return false
	end
	data.funnel[name] = true
	send.custom(player, name, step)
	return true
end

return Funnel
