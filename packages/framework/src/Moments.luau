--!strict
-- Gameplay moment timeline for promo capture (#205). While a capture run records, templates
-- mark the moments a spec's `promo.moments` name (a rare pull, an evolution, a boss kill) as
-- they really happen on the server; the capture bot saves the timeline next to its footage
-- and the clip editor cuts on it. Only real events are marked, so clips never fake gameplay.
-- Marks are ignored when not recording, so live servers pay nothing.

export type Moment = { t: number, kind: string, detail: string? }

local Moments = {}

-- The same kinds as `promo.moments[].kind` (tools/factory/schemas/promo.schema.json).
Moments.KINDS = {
	"rare-pull",
	"hatch",
	"evolution",
	"boss-kill",
	"wave-clear",
	"milestone",
	"rebirth",
	"finish",
	"steal",
	"harvest",
	"tame",
	"transform", -- an avatar transformation bursts into its form (#208 part 8)
}

function Moments.new(clock: (() -> number)?)
	local now = clock or os.clock
	local events: { Moment } = {}
	local listeners: { (player: any, kind: string, detail: string?) -> () } = {}
	local started: number? = nil
	local self = {}

	function self.start()
		table.clear(events)
		started = now()
	end

	-- Listeners run on every mark, recording or not (Milestones awards badges from them).
	-- `player` is who caused the moment when the caller knows it.
	function self.onMark(listener: (player: any, kind: string, detail: string?) -> ())
		table.insert(listeners, listener)
	end

	function self.mark(kind: string, detail: string?, player: any?)
		assert(table.find(Moments.KINDS, kind), `unknown moment kind {kind}`)
		if started then
			table.insert(events, { t = now() - started, kind = kind, detail = detail })
		end
		for _, listener in listeners do
			listener(player, kind, detail)
		end
	end

	-- Stops recording and returns the timeline, oldest first.
	function self.stop(): { Moment }
		started = nil
		return table.clone(events)
	end

	return self
end

-- The one recorder per server that templates mark and a capture run starts and stops.
Moments.shared = Moments.new()

-- Seconds into the footage of the first `kind` moment, or nil when it never happened.
function Moments.first(timeline: { Moment }, kind: string): number?
	for _, moment in timeline do
		if moment.kind == kind then
			return moment.t
		end
	end
	return nil
end

return Moments
