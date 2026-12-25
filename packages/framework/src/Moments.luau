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
	"fail", -- a funny fail other players see (growth research rec 16: fails make clips spread)
	"ragdoll", -- a ragdoll tumble, the slapstick clip format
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

-- The capture run (#328, docs/capture.md): setting the `PromoCapture` attribute on `target`
-- (ServerScriptService) starts `recorder`; clearing it stops it and writes the timeline JSON
-- between the markers with `out` (print), for `lune run tools/trailer/timeline` to extract.
-- Encoding is local (HttpService:JSONEncode works with HTTP off), so nothing leaves Studio.
Moments.BEGIN, Moments.END = "PROMO_TIMELINE_BEGIN", "PROMO_TIMELINE_END"
function Moments.capture(recorder: any, target: any, encode: (any) -> string, out: (string) -> ())
	target:GetAttributeChangedSignal("PromoCapture"):Connect(function()
		if target:GetAttribute("PromoCapture") then
			recorder.start()
		else
			out(Moments.BEGIN)
			out(encode(recorder.stop()))
			out(Moments.END)
		end
	end)
end

-- The JSON of the last timeline in a copied Studio Output log (lines may carry timestamps
-- and sources), or nil and why.
function Moments.fromLog(log: string): (string?, string?)
	local block = nil
	for text in string.gmatch(log, `{Moments.BEGIN}(.-){Moments.END}`) do
		block = text
	end
	local json = block and string.match(block, "%[.*%]")
	if not json then
		return nil, `no {Moments.BEGIN} ... {Moments.END} block with a timeline`
	end
	return json, nil
end

-- Only in a Studio play session, on the server: the switch runs the shared recorder.
local ok, run = pcall(function()
	return (game :: any):GetService("RunService")
end)
if ok and run:IsStudio() and run:IsServer() then
	local http = (game :: any):GetService("HttpService")
	Moments.capture(Moments.shared, (game :: any):GetService("ServerScriptService"), function(v)
		return http:JSONEncode(v)
	end, print)
end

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
