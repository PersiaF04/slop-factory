--!strict
-- MinigameSession (#1756 C2): the one contract every minigame plugs into, so the "why can't I
-- Go", "the tour talks over my game", tutorial and result fixes are written once. Types for
-- the server's per-player Sync and Result pushes and the GoReply (server/GoMinigame), the star
-- rule, the `Minigame` player attribute that marks a player as in a session, and every reason
-- line the client shows (at most 8 words each).
local MinigameSession = {}

export type Phase = "closed" | "lobby" | "intro" | "tutorial" | "play" | "result"
export type Sync = {
	id: string,
	phase: Phase,
	left: number?,
	opensIn: number?,
	step: string?,
	hud: any?,
}
export type Reward = { currency: string?, amount: number?, item: string? }
export type Result = {
	id: string,
	outcome: "win" | "lose" | "done",
	score: number,
	stars: number,
	best: number,
	newBest: boolean,
	rewards: { Reward },
	xp: number,
	level: number,
	rank: number?,
	card: boolean?,
	go: string?, -- a windowed event's MinigameList id: the card's Again travels via GoMinigame
	grade: string?, -- a game's own grade line (the dive's flare grade), already rendered
}

MinigameSession.PHASES = table.freeze({ "closed", "lobby", "intro", "tutorial", "play", "result" })
-- The player attribute set while a session holds them; the tour, toasts and nudges yield to it.
MinigameSession.ATTR = "Minigame"

-- Stars for a score against a spec's { s1, s2, s3 } thresholds (ascending): 0 to 3.
function MinigameSession.stars(spec: { stars: { number }? }?, score: number): number
	local list: { number } = (spec and spec.stars) or {}
	local got = 0
	for i = 1, math.min(#list, 3) do
		if score >= list[i] then
			got = i
		end
	end
	return got
end

-- Who is in a session: the attribute's minigame id, or nil. `player` is anything with
-- GetAttribute/SetAttribute (a Player in game, a fake in specs).
function MinigameSession.active(player: any): string?
	local id = player:GetAttribute(MinigameSession.ATTR)
	return if type(id) == "string" and id ~= "" then id else nil
end

function MinigameSession.enter(player: any, id: string)
	player:SetAttribute(MinigameSession.ATTR, id)
end

-- Clears the mark only while it is still `id`'s: a raid that ends, or a piñata window that
-- shuts, while the player has moved on to a race lobby must not clear the race's mark and
-- bring the plaza HUD back mid-race. Every game passes its own id.
function MinigameSession.leave(player: any, id: string)
	if MinigameSession.active(player) == id then
		player:SetAttribute(MinigameSession.ATTR, nil)
	end
end

-- The reason line for a refused Go (a GoReply's why), short enough for a phone toast.
MinigameSession.TEXT = table.freeze({
	missing = "Not in this game yet",
	cooldown = "One moment, then try again",
	closed = "Closed right now",
	locked = "Unlock this zone first",
	nopad = "Still being built, try soon",
	nochar = "Respawning, try again",
	-- The Patchwork Climb HUD (#1756 O4): stage card, Falls chip, par marker, star glyph.
	stage = "Stage %d",
	tower = "Tower floor %d",
	falls = "Falls %d",
	par = "par %s",
	star = "★",
	starDim = "☆", -- the same outline star the lobby and result cards use
	counter = "Stage %d/%d", -- the checkpoint toast: taken of the course's count (#1756)
	lockedZone = "Unlock %s first", -- `locked` + unlock: the zone name from Config
	notify = "Notify", -- the closed toast's RSVP chip (the update board's NotifyMe)
})

-- The result card's lines (#1760): an outcome title, the NEW BEST stamp, the xp/rank
-- formats, the reward chips and the two intents — at most 8 words each.
MinigameSession.RESULT_TEXT = table.freeze({
	title = "Results",
	win = "Victory!",
	lose = "Out of tries",
	done = "Nice run",
	newBest = "NEW BEST",
	xp = "Lv %d · +%s XP",
	rank = "Friend rank #%d",
	reward = "+%s %s",
	again = "Again",
	leave = "Leave",
})

-- "Opens in 3:12" for a closed window's seconds, "" for nil.
function MinigameSession.opensIn(left: number?): string
	local secs: number = left or 0
	if secs <= 0 then
		return ""
	end
	local s = math.ceil(secs)
	if s >= 3600 then
		return string.format("Opens in %d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
	end
	return string.format("Opens in %d:%02d", s // 60, s % 60)
end

return table.freeze(MinigameSession)
