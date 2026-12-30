--!strict
-- ZonePath (#1756): where the generated zones (shared/ZoneGen) float. Zone k past the spec's
-- last sits on a widening spiral about the hub's column, above Space's top island and rising a
-- little each zone. It zigzags off the spiral by a swing that drifts, and each landmark branches
-- outward, so the path turns at every zone and never closes into a ring or runs straight.
-- Waystation islets mark the way from the zone before: one, or a trail of two to a landmark.
local ZonePath = {}

-- In studs: START radius, ARM between turns, STEP between zones along the spiral, a zigzag
-- of SWAY, landmarks BRANCH outward, the first island at BASE high and each one RISE higher.
ZonePath.PATH = table.freeze({
	start = 1400,
	arm = 1150,
	step = 520,
	sway = 160,
	branch = 260,
	base = 4300,
	rise = 4,
})
ZonePath.GAP = 300 -- no two zone islands' centres closer than this
ZonePath.ISLET = 100 -- nor an islet this close to the islands it links

export type Spot = { x: number, y: number, z: number }

-- The spiral's point k zones along, and the outward unit there.
local function spine(k: number): (number, number, number, number)
	local P = ZonePath.PATH
	local b = P.arm / (2 * math.pi)
	-- Arc length start * theta + b * theta^2 / 2, solved for theta.
	local theta = (-P.start + math.sqrt(P.start * P.start + 2 * b * k * P.step)) / b
	local r = P.start + b * theta
	local ox, oz = math.cos(theta), math.sin(theta)
	return r * ox, r * oz, ox, oz
end

-- Zone k's island centre (k >= 1: zones past the spec's last); `landmark` branches it out.
function ZonePath.at(k: number, landmark: boolean): Spot
	local P = ZonePath.PATH
	local x, z, ox, oz = spine(k)
	local side = if k % 2 == 0 then 1 else -1
	local out = P.sway * side * (0.7 + 0.3 * math.sin(k * 0.37))
		+ (if landmark then P.branch else 0)
	return { x = x + ox * out, y = P.base + P.rise * k, z = z + oz * out }
end

-- The islets between zone k - 1 (the spiral's start for k = 1) and zone k.
function ZonePath.waystations(k: number, landmark: boolean, before: boolean): { Spot }
	local at = ZonePath.at(k, landmark)
	local x0, z0 = spine(k - 1)
	local from = if k > 1 then ZonePath.at(k - 1, before) else { x = x0, y = at.y, z = z0 }
	local out, steps: { number } = {}, if landmark then { 0.33, 0.66 } else { 0.5 }
	for i = 1, #steps do -- indexed: luau-lsp can't iterate the if-expression's union
		local t = steps[i]
		local wobble = 40 * math.sin(k * 1.3 + i)
		table.insert(out, {
			x = from.x + (at.x - from.x) * t + wobble,
			y = from.y + (at.y - from.y) * t - 12,
			z = from.z + (at.z - from.z) * t - wobble,
		})
	end
	return out
end

return table.freeze(ZonePath)
