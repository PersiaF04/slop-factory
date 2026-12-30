--!strict
-- ZoneMap (#1181): pure rules for the Journey pill's paper map of the sky zones. Meadow is at
-- the bottom and a curved dotted kite route winds up to the last zone. A node's state decides
-- its art and its one action; Fly and Unlock are intents the server checks. Text is in TEXT.
local ZoneGen = require("./ZoneGen")

local ZoneMap = {}

ZoneMap.TEXT = table.freeze({
	title = "Sky Map",
	here = "You are here",
	fly = "Fly",
	unlock = "Unlock %s",
	rebirths = "Rebirth %d",
	zoomIn = "+",
	zoomOut = "-",
	close = "×",
	rewards = "Rewards", -- opens the Sky Journey reward track
})

-- Map units are canvas widths: each zone climbs ROW, with PAD above the top zone and below Meadow.
ZoneMap.ROW = 0.42
ZoneMap.PAD = 0.3
ZoneMap.ZOOM = table.freeze({ min = 1, max = 2.5, step = 0.5 })
ZoneMap.GAP = 0.06 -- map units between route dots

ZoneMap.WINDOW = 30 -- islands listed at once: the farthest few, so the map never grows (#1756)
ZoneMap.AHEAD = 2 -- locked generated zones shown past the farthest owned (server/ZoneWorld)

-- The zones the map and the zone bar list for a save whose farthest zone is `reach` (the
-- ZoneReach attribute): the spec's, then the generated ones (shared/ZoneGen) to AHEAD past it,
-- the last WINDOW of them. `from` is the first one's zone number.
local listed: { key: string?, list: { any } } = { key = nil, list = {} }
function ZoneMap.zones(config: any, reach: number?): ({ any }, number)
	local to = math.max(#config.zones, math.min((reach or 0) + ZoneMap.AHEAD, ZoneGen.MAX))
	local from, key = math.max(to - ZoneMap.WINDOW + 1, 1), `{config.name}/{to}`
	if listed.key ~= key then -- kept for one reach: the zone bar asks on every balance change
		local list = {}
		for n = from, to do
			table.insert(list, config.zones[n] or ZoneGen.zone(config, n))
		end
		listed = { key = key, list = list }
	end
	return listed.list, from
end

-- The generated zones whose Zone_ flags the server keeps as a save's farthest zone moves from
-- `was` to `far`: from..to is the map's window (as ZoneMap.zones lists it), lo..hi spans the old
-- window too, so a flag that left it is cleared and at most WINDOW stay replicated.
function ZoneMap.flags(config: any, was: number?, far: number): (number, number, number, number)
	local function window(reach: number): (number, number)
		local to = math.min(reach + ZoneMap.AHEAD, ZoneGen.MAX)
		return math.max(#config.zones + 1, to - ZoneMap.WINDOW + 1), to
	end
	local from, to = window(far)
	local lo, hi = window(was or far)
	return math.min(lo, from), math.max(hi, to), from, to
end

-- The server's loop: sets `player`'s generated Zone_ flags for the window around `far` (owned
-- up to it) and clears those that left it, then records ZoneReach. `id(n)` names zone n.
function ZoneMap.setFlags(config: any, player: any, id: (number) -> string, far: number)
	local lo, hi, from, to = ZoneMap.flags(config, player:GetAttribute("ZoneReach"), far)
	for n = lo, hi do
		player:SetAttribute(`Zone_{id(n)}`, if n >= from and n <= to then n <= far else nil)
	end
	player:SetAttribute("ZoneReach", far)
end

export type Point = { x: number, y: number } -- fractions of the canvas, y down
export type State = "here" | "open" | "ready" | "short" | "gated"
export type View = { owned: boolean, here: boolean, have: number, rebirths: number }

-- Spread 0..1 from a zone id, so the route wiggles the same way on every client.
local function hash(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 1000003
	end
	return (h % 1000) / 999
end

-- Canvas height in canvas widths, for `n` zones.
function ZoneMap.aspect(n: number): number
	return math.max(n - 1, 0) * ZoneMap.ROW + 2 * ZoneMap.PAD
end

-- Where each zone's node sits. The route snakes side to side and never runs straight, with
-- a per-zone jitter so it reads as a hand-drawn map rather than a ladder. x stays within
-- 0.2..0.8, so a node never touches the edge.
function ZoneMap.layout(zones: { { id: string } }): { Point }
	local n, h = #zones, ZoneMap.aspect(#zones)
	local points = {}
	for i, zone in zones do
		local swing = math.sin(i * 1.7) * 0.22 + (hash(zone.id) - 0.5) * 0.16
		local y = ZoneMap.PAD + (n - i) * ZoneMap.ROW
		points[i] = { x = math.clamp(0.5 + swing, 0.2, 0.8), y = y / h }
	end
	return points
end

-- Dots on a curved route from `a` to `b` (canvas fractions), ends left out. The curve bows
-- sideways, flipping direction on every `leg`, so the path loops instead of zig-zagging.
function ZoneMap.route(a: Point, b: Point, aspect: number, leg: number): { Point }
	local ax, ay, bx, by = a.x, a.y * aspect, b.x, b.y * aspect
	local dx, dy = bx - ax, by - ay
	local len = math.sqrt(dx * dx + dy * dy)
	if len == 0 then
		return {}
	end
	local bow = if leg % 2 == 0 then 0.35 else -0.35
	local cx, cy = (ax + bx) / 2 - dy * bow, (ay + by) / 2 + dx * bow
	local dots = {}
	local count = math.max(math.floor(len * 1.15 / ZoneMap.GAP), 2)
	for k = 1, count - 1 do
		local t = k / count
		local u = 1 - t
		local x = u * u * ax + 2 * u * t * cx + t * t * bx
		local y = u * u * ay + 2 * u * t * cy + t * t * by
		table.insert(dots, { x = math.clamp(x, 0, 1), y = y / aspect })
	end
	return dots
end

-- What a node shows. Owned zones are open (or `here`, where the player is now). Locked zones
-- are gated by rebirths first, then ready or short on the balance.
function ZoneMap.state(zone: { cost: number, rebirths: number? }, view: View): State
	if zone.cost == 0 or view.owned then
		return if view.here then "here" else "open"
	elseif view.rebirths < (zone.rebirths or 0) then
		return "gated"
	end
	return if view.have >= zone.cost then "ready" else "short"
end

-- The tag under a node: the marker line, Fly, the rebirths it needs, or its price under the cloud.
function ZoneMap.tag(
	zone: { cost: number, rebirths: number? },
	state: State,
	abbreviate: (number) -> string
): string
	if state == "here" then
		return ZoneMap.TEXT.here
	elseif state == "open" then
		return ZoneMap.TEXT.fly
	elseif state == "gated" then
		return string.format(ZoneMap.TEXT.rebirths, zone.rebirths or 0)
	elseif state == "ready" then
		return string.format(ZoneMap.TEXT.unlock, abbreviate(zone.cost))
	end
	return abbreviate(zone.cost)
end

-- The intent a tap sends: fly to an open zone, buy a ready one, nothing otherwise.
function ZoneMap.action(state: State): ("fly" | "unlock")?
	return if state == "open" then "fly" elseif state == "ready" then "unlock" else nil
end

-- The next zone to work toward: the first one not owned yet (nil when all are open).
function ZoneMap.frontier(states: { State }): number?
	for i, state in states do
		if state ~= "here" and state ~= "open" then
			return i
		end
	end
	return nil
end

-- Zoom after a +/- step or a pinch, kept within ZOOM.
function ZoneMap.zoom(z: number, by: number, pinch: boolean?): number
	local goal = if pinch then z * by else z + by * ZoneMap.ZOOM.step
	return math.clamp(goal, ZoneMap.ZOOM.min, ZoneMap.ZOOM.max)
end

-- Scroll offset (px) that centres a canvas fraction `at` in a window, kept on the canvas.
function ZoneMap.centre(at: number, canvas: number, window: number): number
	return math.clamp(at * canvas - window / 2, 0, math.max(canvas - window, 0))
end

return ZoneMap
