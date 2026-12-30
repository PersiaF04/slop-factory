--!strict
-- DailyPick (#1756 U-DAILY): deterministic daily Atlas level & Race track, reset clock & best line.
local Atlas, RaceTracks = require("./Atlas"), require("./RaceTracks")
local DailyPick = { DAY = 86400 }
-- stylua: ignore
DailyPick.TEXT = table.freeze({
	title = "Daily Picks", kite = "Daily Kite", track = "Track of the Day",
	play = "Play", race = "Race", soon = "Soon", lvl = "Lv %d · %s",
	reset = "Resets in %s", best = "Friends' best: %s · %s", empty = "Friends' best: —",
	streak = "Streak day %d", claim = "Claim", claimed = "Claimed",
	today = "Today: +%s", tomorrow = "Tomorrow: +%s",
})
local function toDay(day: number | string): number
	if type(day) == "number" then
		return math.floor(day)
	end
	local s = day :: string
	local y, m, d = string.match(s, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if not (y and m and d) then
		return Atlas.hash(#s, string.byte(s, 1) or 0)
	end
	local yr, mo, da = tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number
	yr -= if mo <= 2 then 1 else 0
	local era, yoe = yr // 400, yr - (yr // 400) * 400
	local doy = (153 * (mo + if mo > 2 then -3 else 9) + 2) // 5 + da - 1
	return era * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468
end
function DailyPick.dayKey(now: number): number
	return math.floor(now / DailyPick.DAY)
end
function DailyPick.pick(day: number | string, unlocked: number?, raceLevel: number?)
	local key, maxLv = toDay(day), math.max(1, math.floor(unlocked or 1))
	local seed, pool = Atlas.hash(key + 104729, 7919), {} :: { any }
	local cap = if raceLevel ~= nil then math.max(1, math.floor(raceLevel)) else math.huge
	for _, tr in RaceTracks do
		if tr.unlock <= cap then
			pool[#pool + 1] = tr
		end
	end
	pool[1] = pool[1] or RaceTracks[1]
	local lv = Atlas.level(Atlas.hash(key, 3571) % maxLv + 1, seed)
	return { day = key, seed = seed, level = lv, track = pool[Atlas.hash(key, 6133) % #pool + 1] }
end
function DailyPick.resetAt(now: number): number
	local left = DailyPick.DAY - (math.floor(now) % DailyPick.DAY)
	return if left == 0 then DailyPick.DAY else left
end
function DailyPick.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
end
function DailyPick.line(data: { name: string?, score: (string | number)? }?): string
	if data and data.name and data.score ~= nil then
		return string.format(DailyPick.TEXT.best, data.name, tostring(data.score))
	end
	return DailyPick.TEXT.empty
end
return table.freeze(DailyPick)
