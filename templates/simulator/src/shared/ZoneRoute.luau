--!strict
-- ZoneRoute (#1205, part of #1175): the pure rules of the HUD's zone progress bar, drawn as a
-- kite route. The zone you are in sits on the left as a paper emblem, the next zone waits on
-- the right as a dimmed preview, and a little kite flies the dotted string between them as the
-- balance climbs toward the next zone's price. Ticks split the route into SEGMENTS and pop as
-- the kite passes them; at 100% the preview lights and the card glows until the server unlocks
-- it. The server owns the balance and the Zone_<id> attributes; this only decides the look.
-- Emblems are in the shared/Icons format (client/ui/IconArt draws them), tinted per zone.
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

export type Zone = { id: string, name: string, cost: number, space: boolean?, rebirths: number? }
export type State = { here: Zone, next: Zone?, progress: number, pct: number, ready: boolean }

-- Where the route stands: `here` is the last zone owned before the first one still locked
-- (`next`); with every zone owned, `here` is the last zone and there is no `next`. Ready needs
-- the price in hand and the zone's rebirths (`rebirths`, default 0), as Rules.unlockZone does.
function ZoneRoute.state(
	zones: { Zone },
	owned: (id: string) -> boolean,
	balance: number,
	rebirths: number?
): State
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
		ready = nextZone ~= nil
			and balance >= nextZone.cost
			and (rebirths or 0) >= (nextZone.rebirths or 0),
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

local function p(
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?
)
	return table.freeze({ x = x, y = y, w = w, h = h, r = r, tone = tone, round = round })
end
local function art(chit: string, pieces: { any })
	return table.freeze({ chit = chit, pieces = table.freeze(pieces) })
end
-- One emblem per zone family; the medallion takes the zone's tinted sky tokens (ZoneTheme).
ZoneRoute.ART = table.freeze({
	meadow = art("sky", { -- a green hill, a flower on it and a passing cloud
		p(0.5, 0.68, 0.72, 0.36, 0, "buy", true),
		p(0.42, 0.47, 0.04, 0.2, 0, "buy"),
		p(0.42, 0.37, 0.15, 0.15, 0, "premium", true),
		p(0.42, 0.37, 0.05, 0.05, 0, "accent", true),
		p(0.66, 0.3, 0.24, 0.1, 0, "chalk", true),
	}),
	cliff = art("sky", { -- a crag and its ledge, snow on the top, wind streaming past
		p(0.42, 0.62, 0.36, 0.5, 0, "kraft"),
		p(0.62, 0.7, 0.26, 0.3, 0, "kraft"),
		p(0.42, 0.39, 0.36, 0.08, 0, "chalk", true),
		p(0.68, 0.36, 0.24, 0.07, 0, "paper", true),
		p(0.72, 0.48, 0.16, 0.07, 0, "paper", true),
	}),
	storm = art("sky", { -- a thundercloud dropping a gold bolt
		p(0.5, 0.42, 0.6, 0.26, 0, "paper", true),
		p(0.4, 0.33, 0.26, 0.26, 0, "paper", true),
		p(0.6, 0.35, 0.22, 0.22, 0, "paper", true),
		p(0.52, 0.64, 0.1, 0.26, 20, "premium"),
		p(0.47, 0.76, 0.08, 0.16, -20, "premium"),
	}),
	isle = art("sky", { -- a floating island with a tree and its rock keel
		p(0.5, 0.62, 0.3, 0.3, 45, "kraft"),
		p(0.5, 0.52, 0.6, 0.16, 0, "buy", true),
		p(0.58, 0.4, 0.04, 0.14, 0, "kraft"),
		p(0.58, 0.32, 0.16, 0.16, 0, "buy", true),
		p(0.34, 0.3, 0.22, 0.09, 0, "chalk", true),
	}),
	moon = art("skyDeep", { -- a cratered moon and a gold star
		p(0.5, 0.52, 0.56, 0.56, 0, "paper", true),
		p(0.4, 0.44, 0.14, 0.14, 0, "kraft", true),
		p(0.6, 0.62, 0.1, 0.1, 0, "kraft", true),
		p(0.6, 0.4, 0.07, 0.07, 0, "kraft", true),
		p(0.3, 0.3, 0.06, 0.06, 45, "premium"),
	}),
	planet = art("skyDeep", { -- a banded planet in its gold ring
		p(0.5, 0.5, 0.44, 0.44, 0, "accent", true),
		p(0.5, 0.42, 0.34, 0.06, 0, "paper", true),
		p(0.5, 0.53, 0.8, 0.1, -18, "premium", true),
		p(0.7, 0.3, 0.06, 0.06, 45, "chalk"),
	}),
})

-- The emblem for `zoneId`: ground zones go meadow, cliff, storm, then islands; space zones
-- start at the moon, then planets. An unknown id is the first zone's.
function ZoneRoute.art(config: any, zoneId: string?): any
	local ground, space = 0, 0
	for _, zone in config.zones do
		if zone.space then
			space += 1
		else
			ground += 1
		end
		if zone.id == zoneId then
			if zone.space then
				return ZoneRoute.ART[if space == 1 then "moon" else "planet"]
			end
			return ZoneRoute.ART[({ "meadow", "cliff", "storm" })[ground] or "isle"]
		end
	end
	return ZoneRoute.ART.meadow
end

return table.freeze(ZoneRoute)
