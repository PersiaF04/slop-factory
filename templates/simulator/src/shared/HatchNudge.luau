--!strict
-- Stall nudge (#1756): the pure rules of the one-time "hatch something" hint. The economy
-- sim (tests/EconomySim) shows a player who never hatches stalls at a zone gate for days;
-- the fix is a nudge, not a rebalance. A player parked NEAR studs of a locked zone gate for
-- STALL seconds without ever hatching gets one toast naming the nearest egg; the save's
-- `data.hatchNudge` flag keeps it once-ever, so a rejoin or a second stall never repeats it.
local HatchNudge = {}

HatchNudge.STALL = 600 -- seconds parked at a locked gate before the nudge (10 min)
HatchNudge.NEAR = 20 -- studs from a gate's step that count as standing at it
HatchNudge.SHOW = 8 -- seconds the toast stays up

-- Player-facing strings (a string table, never a literal in a client).
HatchNudge.TEXT = table.freeze({
	hint = "Hatch critters to multiply your %s — the %s is nearest", -- currency, egg name
})

export type Pos = { x: number, z: number }
export type Gate = { zone: string, x: number, z: number }
export type Egg = { id: string, name: string, x: number, z: number }

-- Whether the save ever hatched: the hatch counter Rules.hatch keeps, so an old save's
-- pets count even after a trade emptied the inventory.
function HatchNudge.hatched(data: any): boolean
	return data ~= nil and (data.hatched or 0) > 0
end

-- The one-time gate: parked STALL seconds at a locked gate, never hatched, not shown yet.
function HatchNudge.shouldNudge(stallSeconds: number, hatched: boolean, shown: boolean?): boolean
	return stallSeconds >= HatchNudge.STALL and not hatched and shown ~= true
end

-- A locked gate within NEAR studs of `pos`, else nil. `gates` are the world's ZoneGate
-- spots; `locked(zoneId)` asks the save (Rules.isUnlocked's inverse on the server).
function HatchNudge.stalledAt(gates: { Gate }, pos: Pos, locked: (zoneId: string) -> boolean): Gate?
	for _, gate in gates do
		if
			locked(gate.zone)
			and (gate.x - pos.x) ^ 2 + (gate.z - pos.z) ^ 2 <= HatchNudge.NEAR ^ 2
		then
			return gate
		end
	end
	return nil
end

-- The egg stand nearest `pos` by map square, else nil on an empty list.
function HatchNudge.nearestEgg(eggs: { Egg }, pos: Pos): Egg?
	local best, dist = nil, math.huge
	for _, egg in eggs do
		local d = (egg.x - pos.x) ^ 2 + (egg.z - pos.z) ^ 2
		if d < dist then
			best, dist = egg, d
		end
	end
	return best
end

-- The toast's line: names the egg the nudge points at, in the train currency's terms.
function HatchNudge.hint(egg: Egg, currency: string): string
	return string.format(HatchNudge.TEXT.hint, currency, egg.name)
end

return table.freeze(HatchNudge)
