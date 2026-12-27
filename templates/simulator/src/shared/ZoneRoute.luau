--!strict
-- ZoneRoute (#1205, part of #1175): the pure rules of the HUD's zone progress bar, drawn as a
-- kite route. The zone you are in sits on the left as a paper emblem, the next zone waits on
-- the right as a dimmed preview, and a little kite flies the dotted string between them as the
-- balance climbs toward the next zone's price. Ticks split the route into SEGMENTS and pop as
-- the kite passes them; at 100% the preview lights and the card glows until the server unlocks
-- it. The server owns the balance and the Zone_<id> attributes; this only decides the look.
local LevelBar = require("./LevelBar")

local ZoneRoute = {}

-- Player-facing strings (the HardcodedUi gate, #156): one table so it can be translated.
ZoneRoute.TEXT = table.freeze({
	progress = "%s %d%%", -- the next zone's name and the share of its price in hand
})

ZoneRoute.SEGMENTS = 5 -- the route in fifths: ticks 1..4 on the string, the 5th is the preview
ZoneRoute.MIN_FILL = 0.03 -- an empty route still shows the kite leaving the emblem
ZoneRoute.GLOW = table.freeze({ period = 1.6, low = 0.8, high = 0.1 }) -- ready glow transparency
ZoneRoute.BOB = table.freeze({ period = 2.2, lift = 0.12, tilt = 9 }) -- the kite's hover

export type Zone = { id: string, name: string, cost: number, space: boolean? }
export type State = { here: Zone, next: Zone?, progress: number, pct: number, ready: boolean }

-- Where the route stands: `here` is the last zone owned before the first one still locked
-- (`next`); with every zone owned, `here` is the last zone and there is no `next`.
function ZoneRoute.state(zones: { Zone }, owned: (id: string) -> boolean, balance: number): State
	local here, nextZone = zones[1], nil
	for _, zone in zones do
		if zone.cost <= 0 or owned(zone.id) then
			here = zone
		else
			nextZone = zone
			break
		end
	end
	local progress = if nextZone then math.clamp(balance / nextZone.cost, 0, 1) else 1
	return table.freeze({
		here = here,
		next = nextZone,
		progress = progress,
		pct = math.floor(progress * 100 + 1e-9),
		ready = nextZone ~= nil and balance >= nextZone.cost,
	})
end

-- The route's fill, never quite empty.
function ZoneRoute.fill(state: State): number
	return math.max(state.progress, ZoneRoute.MIN_FILL)
end

-- The card's line: "Windy Cliffs 72%", or `done` (Rules.HUD_TEXT.allZones) past the last zone.
function ZoneRoute.label(state: State, done: string): string
	local nextZone = state.next
	return if nextZone
		then string.format(ZoneRoute.TEXT.progress, nextZone.name, state.pct)
		else done
end

-- Tick `i`'s spot along the string, and the ticks a fill change reaches (none on a drop).
function ZoneRoute.tick(i: number): number
	return LevelBar.at(i, ZoneRoute.SEGMENTS)
end
function ZoneRoute.crossed(from: number, to: number): { number }
	return LevelBar.crossed(from, to, ZoneRoute.SEGMENTS)
end
function ZoneRoute.reached(i: number, progress: number): boolean
	return LevelBar.reached(i, ZoneRoute.SEGMENTS, progress)
end

-- The ready glow's UIStroke transparency at clock `t`: breathing between low and high.
function ZoneRoute.glow(t: number): number
	local g = ZoneRoute.GLOW
	local k = 0.5 - 0.5 * math.cos(2 * math.pi * t / g.period)
	return g.low + (g.high - g.low) * k
end

-- The kite's hover at clock `t` in `wind` (0..1): a lift (share of the route's height) and tilt.
function ZoneRoute.bob(t: number, wind: number): (number, number)
	local b, w = ZoneRoute.BOB, math.clamp(wind, 0, 1)
	local a = 2 * math.pi * t / b.period
	return -b.lift * w * (0.5 + 0.5 * math.sin(a)), b.tilt * w * math.sin(a + 1.1)
end

return table.freeze(ZoneRoute)
