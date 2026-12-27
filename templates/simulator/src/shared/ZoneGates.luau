--!strict
-- Zone gates' pure rules (#1193, part of #1175): one paper-craft archway per paid zone on the
-- hub's rim, each turned toward its island, and signposts where the hub's paths leave the
-- plaza. This decides where gates stand, what a gate's card says for one player, and which
-- gates just opened (the unlock burst). The server owns every unlock and every trip: a gate
-- only fires the UnlockZone and EnterZone intents, which check the save.
local ZoneGates = {}

ZoneGates.TAG = "ZoneGate" -- CollectionService tag on each built gate; its Zone attribute names it
ZoneGates.RING = 0.83 -- gates stand this share of the hub's main disc out, past the plaza
ZoneGates.CLEAR = 10 -- studs of open grass each side of a gate
ZoneGates.APART = 30 -- studs between two gates
ZoneGates.NUDGE = 3 -- degrees per step when a gate's heading is blocked; it tries both ways
ZoneGates.SWEEP = 60 -- the most a gate turns off its island's heading before it is left out

-- Player-facing strings (a string table, never a literal in a client).
ZoneGates.TEXT = table.freeze({
	travel = "Fly there",
	unlock = "Unlock",
	open = "Open",
	locked = "Locked",
	price = "%s %s", -- amount, currency
	rebirths = "Needs %d rebirths",
	short = "Need %s more",
	opened = "Unlocked!",
})

export type Box = { x: number, z: number, ex: number, ez: number } -- Landmarks.Box
export type Spot = { zone: string, x: number, z: number, angle: number }
export type View = { open: boolean, balance: number, rebirths: number }
export type State = "open" | "ready" | "rebirths" | "short"

-- The zones that get a gate: every paid zone, in spec order (a free zone is always open).
function ZoneGates.zones(config: any): { any }
	local out = {}
	for _, zone in config.zones or {} do
		if (zone.cost or 0) > 0 then
			table.insert(out, zone)
		end
	end
	return out
end

-- Each gated zone's heading from the hub: toward its island where the map has one (`known`,
-- radians by zone id), else spread evenly through the widest gaps the known ones leave.
function ZoneGates.headings(
	zones: { any },
	known: { [string]: number? }
): { { zone: string, angle: number } }
	local out, taken, loose = {}, {}, {}
	for _, zone in zones do
		local a = known[zone.id]
		if a then
			table.insert(taken, a % (2 * math.pi))
			table.insert(out, { zone = zone.id, angle = a })
		else
			table.insert(loose, zone.id)
		end
	end
	for _, id in loose do -- each loose gate halves the widest gap left
		table.sort(taken)
		local best, at = -1, 0
		for i, a in taken do
			local b = if i < #taken then taken[i + 1] else taken[1] + 2 * math.pi
			if b - a > best then
				best, at = b - a, a + (b - a) / 2
			end
		end
		at = if #taken == 0 then 0 else at % (2 * math.pi)
		table.insert(taken, at)
		table.insert(out, { zone = id, angle = at })
	end
	return out
end

-- Gate spots round `centre`, each `ring` studs out at its zone's `heading` (radians, from
-- atan2(dz, dx)), nudged off scenery, path lanes (`lanes`, headings) and earlier gates. A zone
-- with no open spot within SWEEP is left out.
function ZoneGates.plan(
	centre: { x: number, z: number },
	ring: number,
	headings: { { zone: string, angle: number } },
	blocked: { Box },
	lanes: { number }
): { Spot }
	local spots: { Spot } = {}
	local function free(angle: number): (number?, number?)
		local x, z = centre.x + math.cos(angle) * ring, centre.z + math.sin(angle) * ring
		for _, lane in lanes do
			local off = math.abs((angle - lane + math.pi) % (2 * math.pi) - math.pi)
			if off * ring < ZoneGates.CLEAR * 2 then
				return nil
			end
		end
		for _, b in blocked do
			local c = ZoneGates.CLEAR
			if math.abs(x - b.x) < b.ex + c and math.abs(z - b.z) < b.ez + c then
				return nil
			end
		end
		for _, s in spots do
			if (s.x - x) ^ 2 + (s.z - z) ^ 2 < ZoneGates.APART ^ 2 then
				return nil
			end
		end
		return x, z
	end
	for _, h in headings do
		for step = 0, math.floor(ZoneGates.SWEEP / ZoneGates.NUDGE) * 2 do
			local turn = math.rad(ZoneGates.NUDGE)
				* math.ceil(step / 2)
				* (if step % 2 == 0 then 1 else -1)
			local x, z = free(h.angle + turn)
			if x and z then
				table.insert(spots, { zone = h.zone, x = x, z = z, angle = h.angle + turn })
				break
			end
		end
	end
	return spots
end

-- Signposts where the hub's paths leave the plaza: one beside each lane (`lanes`, headings from
-- `centre`), the first of SIDES studs off it (either side) and of AT (shares of the gate `ring`)
-- that misses scenery and the path's own planks (both in `blocked`). Its boards point at the BOARDS gates (`spots`) nearest
-- the lane's heading, nearest first. A lane with no clear spot gets no post.
ZoneGates.POST =
	table.freeze({ at = { 0.7, 0.6, 0.8 }, sides = { 9, 14, 20 }, clear = 3, boards = 3 })
export type Post = { x: number, z: number, boards: { { zone: string, angle: number } } }

local function off(a: number, b: number): number
	return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
end

function ZoneGates.posts(
	centre: { x: number, z: number },
	ring: number,
	lanes: { number },
	spots: { Spot },
	blocked: { Box }
): { Post }
	local P, out = ZoneGates.POST, {}
	local function clear(x: number, z: number): boolean
		for _, b in blocked do
			if math.abs(x - b.x) < b.ex + P.clear and math.abs(z - b.z) < b.ez + P.clear then
				return false
			end
		end
		return true
	end
	for _, lane in lanes do
		local near = table.clone(spots)
		table.sort(near, function(a, b)
			return off(a.angle, lane) < off(b.angle, lane)
		end)
		local x, z
		for _, step in P.sides do -- nearest the path first
			for _, at in P.at do
				for side = 1, -1, -2 do
					local r, s = ring * at, step * side
					local px = centre.x + math.cos(lane) * r - math.sin(lane) * s
					local pz = centre.z + math.sin(lane) * r + math.cos(lane) * s
					if not x and clear(px, pz) then
						x, z = px, pz
					end
				end
			end
		end
		if x and z and #near > 0 then
			local boards = {}
			for i = 1, math.min(#near, P.boards) do
				local g = near[i]
				table.insert(boards, { zone = g.zone, angle = math.atan2(g.z - z, g.x - x) })
			end
			table.insert(out, { x = x, z = z, boards = boards })
		end
	end
	return out
end

-- A gate's state for one player: open, ready to buy, short of rebirths, or short of currency.
function ZoneGates.state(zone: any, view: View): State
	if view.open then
		return "open"
	elseif view.rebirths < (zone.rebirths or 0) then
		return "rebirths"
	end
	return if view.balance >= zone.cost then "ready" else "short"
end

-- What a gate's card shows: the zone's name, its price, the requirement line and the prompt's
-- action. `abbreviate` formats big numbers (Rules.abbreviate).
function ZoneGates.card(zone: any, state: State, view: View, currency: string, abbreviate: any)
	local T = ZoneGates.TEXT
	local price = string.format(T.price, abbreviate(zone.cost), currency)
	local needs = if state == "rebirths"
		then string.format(T.rebirths, zone.rebirths)
		elseif state == "short" then string.format(
			T.short,
			abbreviate(zone.cost - view.balance)
		)
		else nil
	return {
		title = zone.name,
		price = if state == "open" then T.open else price,
		needs = needs,
		action = if state == "open" then T.travel else T.unlock,
		locked = state ~= "open",
	}
end

-- The gates that opened between two views ({ [zoneId] = open }): their unlock bursts play.
-- The first view (nil) opens nothing, so zones bought before joining load in quietly.
function ZoneGates.opened(before: { [string]: boolean }?, now: { [string]: boolean }): { string }
	local out = {}
	if before then
		for id, open in now do
			if open and not before[id] then
				table.insert(out, id)
			end
		end
		table.sort(out)
	end
	return out
end

return table.freeze(ZoneGates)
