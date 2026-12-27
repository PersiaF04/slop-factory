--!strict
-- MiniMap (#1200, part of #1175): the pure rules behind the HUD's paper minimap (a north-up card
-- on desktop and console) and its compass strip (touch screens). North is -Z. Bearings and the
-- camera's heading are degrees clockwise from north, so a heading is a GuiObject.Rotation as is.
-- The objective is the first paid zone the server has not flagged open (Zone_<id>); the client
-- only points at it, the server still checks every unlock. Text is in TEXT, ready to translate.
local MiniMap = {}

MiniMap.TEXT = table.freeze({
	distance = "%s studs", -- the objective's pip: "1.2K studs"
	goal = "%s  %s", -- the card's goal chip: "Storm Peak  1.2K studs"
	north = "N",
	east = "E",
	south = "S",
	west = "W",
})

MiniMap.RANGE = 240 -- studs from the player to the card's edge
MiniMap.FOV = 150 -- degrees of heading the compass strip spans
MiniMap.NEAR = 3 -- thermals and chests shown at most, nearest first
MiniMap.EDGE = 0.08 -- an off-card objective pins this far inside the card's edge
MiniMap.REFRESH = 0.2 -- seconds between redraws: 5 Hz, never per frame

export type Pin = { x: number, z: number }

local function wrap(degrees: number): number -- into (-180, 180]
	local d = degrees % 360
	return if d > 180 then d - 360 else d
end

-- Degrees clockwise from north of the flat offset (dx, dz); 0 for no offset.
function MiniMap.bearing(dx: number, dz: number): number
	if dx == 0 and dz == 0 then
		return 0
	end
	return math.deg(math.atan2(dx, -dz)) % 360
end

-- Where (dx, dz) studs from the player falls on the north-up card, 0..1 each way with the player
-- at the middle. `pin` holds a farther point on the card's rim (EDGE inside), on its bearing;
-- without it a point past RANGE comes back nil. The second value says it was pinned.
function MiniMap.project(dx: number, dz: number, pin: boolean?): (number?, number?, boolean)
	local u, v = dx / (2 * MiniMap.RANGE), dz / (2 * MiniMap.RANGE)
	local reach = math.max(math.abs(u), math.abs(v))
	if reach <= 0.5 then
		return 0.5 + u, 0.5 + v, false
	elseif not pin then
		return nil, nil, false
	end
	local k = (0.5 - MiniMap.EDGE) / reach
	return 0.5 + u * k, 0.5 + v * k, true
end

-- A square zone pad, `half` studs from its centre (dx, dz) to each side: its centre and width
-- on the card, unclamped (the card clips its border).
function MiniMap.area(dx: number, dz: number, half: number, range: number): (number, number, number)
	return 0.5 + dx / (2 * range), 0.5 + dz / (2 * range), half / range
end

-- Where a bearing sits on the compass strip facing `heading`, 0..1 left to right; nil outside
-- its `fov`, unless `pin` holds it to the nearer end (the objective never leaves the strip).
function MiniMap.tape(bearing: number, heading: number, fov: number, pin: boolean?): number?
	local rel = wrap(bearing - heading)
	if math.abs(rel) > fov / 2 then
		return if pin then (if rel < 0 then 0 else 1) else nil
	end
	return 0.5 + rel / fov
end

-- The strip's tick marks in view: every 15 degrees, with the four letters on the cardinals.
function MiniMap.ticks(heading: number, fov: number): { { t: number, label: string? } }
	local T, out = MiniMap.TEXT, {}
	local letters = { [0] = T.north, [90] = T.east, [180] = T.south, [270] = T.west }
	for degrees = 0, 345, 15 do
		local t = MiniMap.tape(degrees, heading, fov)
		if t then
			table.insert(out, { t = t, label = letters[degrees] })
		end
	end
	table.sort(out, function(a, b)
		return a.t < b.t
	end)
	return out
end

-- The `n` pins nearest (x, z) within `range` studs, nearest first.
function MiniMap.nearest(pins: { Pin }, x: number, z: number, n: number, range: number): { Pin }
	local near = {}
	for _, p in pins do
		local d = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		if d <= range then
			table.insert(near, { pin = p, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(n, #near) do
		out[i] = near[i].pin
	end
	return out
end

-- The objective: the first zone that costs something and is not open yet, or nil.
function MiniMap.objective(zones: { any }, open: (id: string) -> boolean): any?
	for _, zone in zones do
		if (zone.cost or 0) > 0 and not open(zone.id) then
			return zone
		end
	end
	return nil
end

-- "85 studs", "1.2K studs": whole studs, then thousands.
function MiniMap.distance(studs: number): string
	local s = math.max(0, math.floor(studs + 0.5))
	local shown = if s < 1000 then tostring(s) else string.format("%.1fK", s / 1000)
	return string.format(MiniMap.TEXT.distance, (string.gsub(shown, "%.0K", "K")))
end

-- One redraw's view from a world snapshot `w`: you at (x, z) looking along `look`, the zone
-- pads, the thermals and chests found so far and the objective's pad. The card's view holds
-- (u, v) spots and the zones' names; the strip's (`strip`) holds tape positions and its ticks.
function MiniMap.view(w: any, strip: boolean): any
	local heading = MiniMap.bearing(w.look.x, w.look.z)
	local function spot(p: any, pin: boolean?): any
		local dx, dz = p.x - w.x, p.z - w.z
		if strip then
			return MiniMap.tape(MiniMap.bearing(dx, dz), heading, MiniMap.FOV, pin)
		end
		local u, v = MiniMap.project(dx, dz, pin)
		return u and { u = u, v = v }
	end
	local out: any = { heading = heading, zones = {}, thermals = {}, chests = {} }
	out.ticks = if strip then MiniMap.ticks(heading, MiniMap.FOV) else nil
	for _, z in if strip then {} else w.zones do
		local dx, dz = z.x - w.x, z.z - w.z
		local u, v, size = MiniMap.area(dx, dz, z.half, MiniMap.RANGE)
		local here = math.abs(dx) <= z.half and math.abs(dz) <= z.half
		table.insert(out.zones, { u = u, v = v, w = size, here = here, name = z.name })
	end
	for _, kind in { "thermals", "chests" } do -- behind you, a strip leaves them out
		for _, p in MiniMap.nearest(w[kind], w.x, w.z, MiniMap.NEAR, MiniMap.RANGE) do
			local at = spot(p)
			if at and kind == "chests" then
				at = if strip then { t = at } else at
				at.ready = (p :: any).ready == true
			end
			if at then
				table.insert(out[kind], at)
			end
		end
	end
	local o = w.objective
	if o then
		local at = spot(o, true)
		local d = MiniMap.distance(math.sqrt((o.x - w.x) ^ 2 + (o.z - w.z) ^ 2))
		out.objective = if strip
			then { id = o.id, t = at, text = d }
			else { id = o.id, u = at.u, v = at.v, text = d, name = o.name }
	end
	return out
end

return table.freeze(MiniMap)
