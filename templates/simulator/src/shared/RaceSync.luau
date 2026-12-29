--!strict
-- RaceSync (#1756 R2, #1862): one player's race payload — { phase rides on the remote;
-- countdown, track, lap, place, of, next, meter, drafted, result } for the HUD and the
-- placement card. Per-call fields in `extra` win over the racer's live numbers.
local RaceSync = {}

function RaceSync.fields(loop: any, trackId: any, racerCount: number, r: any, extra: any): any
	local more = { track = trackId, of = racerCount }
	for k, v in extra or {} do
		more[k] = v
	end
	if r then
		more.lap, more.next = more.lap or r.run.lap, more.next or r.run.next
		more.place = more.place or loop.place(r.id)
		more.meter, more.drafted = more.meter or r.meter, more.drafted or r.draft
	end
	-- The field roster (#1902 R12): remote rigs, bot gliders and real minimap
	-- dots all read it — `self` marks the recipient by name.
	if not more.racers and loop and loop.field then
		more.racers = loop.field(if r and r.id then (r.id :: any).Name else nil)
	end
	return more
end

return table.freeze(RaceSync)
