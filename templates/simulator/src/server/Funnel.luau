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

-- The minigame tutorials' legs (#1756): a guided run's start, finish and skip. Three names
-- cover every game — the save's mark keys on the minigame id, and the event's value is the
-- game's index in MinigameList.TEXT.rows so the reports split by game. "Skip" is the only
-- server-side not-finished signal: leaving the run (or the game) mid-tutorial.
Funnel.TUTOR = table.freeze(
	{ start = "TutorStarted", finish = "TutorFinished", skip = "TutorSkipped" } :: { [string]: string }
)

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

-- Logs minigame `id`'s tutorial `kind` once per save; `index` is its MinigameList row and the
-- event's value. The tutorials themselves are once-only (data.tutorials marks done forever),
-- so once-per-save legs are right: start counts the first guided entry, finish the one saved
-- completion, skip the first abandoned attempt. Returns true when this call fired.
function Funnel.tutor(
	send: any,
	player: any,
	data: any,
	id: string,
	kind: string,
	index: number
): boolean
	local name = Funnel.TUTOR[kind]
	assert(name ~= nil, `unknown tutor funnel kind {kind}`)
	data.funnel = if type(data.funnel) == "table" then data.funnel else {}
	local mark = `{name}:{id}`
	if data.funnel[mark] then
		return false
	end
	data.funnel[mark] = true
	send.custom(player, name, index)
	return true
end

return Funnel
