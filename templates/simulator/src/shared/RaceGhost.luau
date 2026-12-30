--!strict
-- RaceGhost (#1756 R2, #1862): the per-track best lap kept on the save — `raceLaps`
-- is a { trackId = seconds } map (save v8: the old `raceBest` timed the courses before
-- they went map-wide, so it stays put, unread). read gives the ghost's pace, write
-- updates it and reports the gap this run closed (or lost) for the placement card.
local RaceGhost = {}

local function field(data: any): any
	data.raceLaps = data.raceLaps or {}
	return data.raceLaps
end

-- The player's best on `trackId` in seconds, or nil on the first run.
function RaceGhost.read(data: any, trackId: any): number?
	return if data and data.raceLaps then data.raceLaps[trackId] else nil
end

-- A finishing `time` on `trackId`: writes a new best when beaten and returns the gap
-- to the previous best (negative = faster), nil on a first run.
function RaceGhost.write(data: any, trackId: any, time: number): number?
	if not data then
		return nil
	end
	local best = field(data)[trackId]
	if not best or time < best then
		field(data)[trackId] = time
	end
	return best and time - best or nil
end

return table.freeze(RaceGhost)
