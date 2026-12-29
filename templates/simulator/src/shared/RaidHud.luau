--!strict
-- The Patchwork raid HUD's pure rules (#1189): the Iron Sovereign's health from the shields
-- left, its phase markers, the raid clock, the party list and the victory / defeat card. The
-- server owns every number (server/Raid publishes RaidSync); this only shapes it for the view.
--
--   local hp = RaidHud.health(state)              -- 0..1, the shields still up
--   local text, urgent = RaidHud.clock(state.left)
--   local rows = RaidHud.party(state.party, state.me)
local RaidHud = {}

-- Player-facing strings (a string table, never a literal in a client).
RaidHud.TEXT = table.freeze({
	boss = "Sovereign",
	clock = "%d:%02d",
	shields = "%d/%d",
	you = "You",
	row = "#%d %s · %d", -- a party chip: rank, name, damage
	won = "Sovereign Unmasked!",
	lost = "The Sovereign Holds",
	wonBody = "+%s Static",
	lostBody = "%d shields left",
	joinBody = "Tap a shield pad to join the next raid",
	again = "Raid again",
	leave = "Leave",
	stats = "Time %s · Damage %s · %s", -- the end card's line; the last part is best / newBest
	best = "Best %s",
	newBest = "New best!",
	star = "★",
	starDim = "☆",
	-- The Sovereign Raid's phases (#1756 A3): the step names, the gears carry chip and the
	-- core prompt on the bar, the MVP rows and the practice badge on the end card.
	steps = table.freeze({ shields = "Shields", gears = "Gears", core = "Core" }),
	carry = "Carrying a core",
	slow = "Slow while carrying",
	core = "Core %d/%d",
	dive = "Dive through the rings!",
	stat = "%d %s", -- a phase MVP's count worded by its measure: "212 taps"
	measure = table.freeze({ taps = "taps", cores = "cores", damage = "damage" }),
	practice = "Practice",
	hit = "Hit",
})

RaidHud.PHASES = 3 -- the Sovereign's health splits into three phases, a marker at each seam
RaidHud.URGENT = 30 -- seconds left when the clock turns urgent
RaidHud.PARTY = 4 -- party rows: the top three, then you
RaidHud.CARD = 15 -- seconds the end card stays up: time to read it and pick a button
RaidHud.STARS = table.freeze({ 0, 0.1, 0.25 }) -- the boss share a win needs for 1, 2, 3 stars

export type Member = { name: string, taps: number }
export type Me = { rank: number, taps: number }
export type Row = { name: string, taps: number, rank: number, me: boolean }

-- The Sovereign's health, 0..1: the share of shields still up (0 before a raid has any).
function RaidHud.health(state: any): number
	local total = state and state.total or 0
	return if total > 0 then math.clamp((state.shields or 0) / total, 0, 1) else 0
end

-- The phase seams on the bar, as fractions of its width from the left.
function RaidHud.markers(): { number }
	local out = {}
	for i = RaidHud.PHASES - 1, 1, -1 do
		table.insert(out, i / RaidHud.PHASES)
	end
	return out
end

-- The Sovereign's phase: 1 at full health, PHASES in its last third.
function RaidHud.phase(health: number): number
	return math.clamp(RaidHud.PHASES - math.ceil(health * RaidHud.PHASES) + 1, 1, RaidHud.PHASES)
end

-- "m:ss" for the seconds left, and whether the clock is urgent.
function RaidHud.clock(secs: number?): (string, boolean)
	local s = math.max(0, math.floor(secs or 0))
	return string.format(RaidHud.TEXT.clock, s // 60, s % 60), s <= RaidHud.URGENT
end

-- Shields broken between two states of the same raid (0 across a new raid or a reset).
function RaidHud.hits(prev: any, state: any): number
	if not prev or not state or prev.total ~= state.total then
		return 0
	end
	return math.max(0, (prev.shields or 0) - (state.shields or 0))
end

-- The party rows: the server's top list (rank order) with you last when you rank below it.
function RaidHud.party(top: { Member }?, me: Me?): { Row }
	local rows: { Row } = {}
	local below = me ~= nil and me.rank > RaidHud.PARTY -- your row takes the last slot
	local list: { Member } = top or {}
	for i, m in list do
		if i > RaidHud.PARTY - (if below then 1 else 0) then
			break
		end
		local mine = me ~= nil and me.rank == i
		table.insert(
			rows,
			{ name = if mine then RaidHud.TEXT.you else m.name, taps = m.taps, rank = i, me = mine }
		)
	end
	if me and below then
		table.insert(rows, { name = RaidHud.TEXT.you, taps = me.taps, rank = me.rank, me = true })
	end
	return rows
end

-- The end card's MVP rows (#1756 A3): `state.mvps[phase] = { name, stat, me }` from the server
-- shaped in phase order, the stat worded by the phase's own measure, number first ("212 taps").
export type MvpRow = { phase: string, name: string, stat: string, me: boolean }

function RaidHud.mvps(state: any, phases: any): { MvpRow }
	local rows: { MvpRow } = {}
	for _, phase in phases.ORDER do
		local m = state and state.mvps and state.mvps[phase]
		if m then
			table.insert(rows, {
				phase = phase,
				name = m.name or "?",
				stat = string.format(
					RaidHud.TEXT.stat,
					m.stat or 0,
					RaidHud.TEXT.measure[phases.MEASURE[phase]]
				),
				me = m.me == true,
			})
		end
	end
	return rows
end

-- A raider's share of the boss, 0..1: damage over every shield's taps (`hp` each), win or lose.
function RaidHud.share(damage: number, total: number?, hp: number): number
	local all = (total or 0) * hp
	return if all > 0 then math.clamp(damage / all, 0, 1) else 0
end

-- Stars for the end card: none on a loss, then by the share of the boss you took down.
function RaidHud.stars(won: boolean, share: number): number
	local got = 0
	for i, need in RaidHud.STARS do
		got = if won and share >= need then i else got
	end
	return got
end

-- The best damage after this raid, and whether this raid set it.
function RaidHud.best(prev: number, damage: number): (number, boolean)
	return math.max(prev, damage), damage > prev
end

-- Seconds the raid took: a win lands inside the "on" window, a loss used all of it.
function RaidHud.took(state: any, length: number): number
	return if state.phase == "on" then math.clamp(length - (state.left or 0), 0, length) else length
end

-- The end card for a finished raid: its title, body and tone ("buy" won, "close" lost), or nil
-- while it runs. `win` is the Static a joined player was paid; `fmt` formats it. A practice
-- raid pays `phases.PRACTICE.reward` of it and says Practice.
function RaidHud.card(
	state: any,
	win: number,
	fmt: (number) -> string,
	phases: any?
): { [string]: any }?
	local result = state and state.result
	if result ~= "won" and result ~= "lost" then
		return nil
	end
	local joined = state.me ~= nil and state.me.taps > 0
	local pay = if state.practice and phases
		then math.floor(win * phases.PRACTICE.reward + 0.5)
		else win
	local body = if not joined
		then RaidHud.TEXT.joinBody
		elseif result == "won" then string.format(RaidHud.TEXT.wonBody, fmt(pay))
		else string.format(RaidHud.TEXT.lostBody, state.shields or 0)
	return {
		title = if result == "won" then RaidHud.TEXT.won else RaidHud.TEXT.lost,
		body = body,
		tone = if result == "won" then "buy" else "close",
		practice = state.practice == true,
	}
end

return table.freeze(RaidHud)
