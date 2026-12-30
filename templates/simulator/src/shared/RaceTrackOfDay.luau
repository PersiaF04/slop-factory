--!strict
-- RaceTrackOfDay (#1756): the lobby banner's daily track — a stub for the
-- RaceTrackGen stack's API. Today the pick is the UTC day-number mod #RaceTracks,
-- so every racer sees the same "track of the day"; the generated-track swap lands
-- behind pick() when that stack ships.
local RaceTracks = require("./RaceTracks")
local RaceTrackOfDay = {}

-- A monotonically increasing day-number from an os.date("!*t") table.
function RaceTrackOfDay.dayNumber(t: any): number
	return (t.year or 0) * 366 + (t.yday or t.day or 1)
end

-- The day's track: day-number mod the roster — same day, same track everywhere;
-- consecutive days rotate through RaceTracks.
function RaceTrackOfDay.pick(t: any): any
	return RaceTracks[RaceTrackOfDay.dayNumber(t) % #RaceTracks + 1]
end

-- Today's pick on the UTC clock (what the lobby banner calls).
function RaceTrackOfDay.today(): any
	return RaceTrackOfDay.pick(os.date("!*t"))
end

return table.freeze(RaceTrackOfDay)
