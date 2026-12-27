--!strict
-- CritterHops (#1217, part of #1175): the pure motion your following critters add on top of
-- their hover bob (CritterPlates.bob). On an equip change (and a respawn) they hop twice,
-- left to right, the second hop lower; when you land from a fall they dip and nod in a damped
-- spring that grows with how hard you landed, a squash a glide barely shows and a dive shows
-- most. Both return 0 when motion is gated (reduced motion, Effects: Lite).
--
--   local y = CritterHops.hop(now - equippedAt, slot)
--   local dip, nod = CritterHops.land(now - landedAt, CritterHops.impact(fallSpeed))
--   slot.CFrame = CFrame.new(rest + Vector3.yAxis * (bob + y + dip)) * CFrame.Angles(nod, 0, 0)
local CritterHops = {}

CritterHops.TUNING = table.freeze({
	hop = 1.6, -- studs of the first hop
	second = 0.55, -- the second hop's share of the first
	hopTime = 0.3, -- seconds a hop
	stagger = 0.09, -- seconds between neighbouring slots, so a row hops left to right
	dip = 1.1, -- studs the hardest landing squashes them down
	nod = math.rad(16), -- and tips them forward
	landTime = 0.6, -- seconds until a landing has settled
	wobble = 2.5, -- spring cycles in that time
	minFall = 14, -- studs/s of fall that barely register
	fullFall = 70, -- and that land at full squash
})

local HOPS = 2

-- Height in studs of slot `slot`'s happy hop, `age` seconds after the equip change.
function CritterHops.hop(age: number, slot: number, still: boolean?): number
	local k = CritterHops.TUNING
	local a = age - (math.max(slot, 1) - 1) * k.stagger
	if still or a < 0 or a >= HOPS * k.hopTime then
		return 0
	end
	local n = math.floor(a / k.hopTime) -- 0 for the first hop, 1 for the second
	local u = (a - n * k.hopTime) / k.hopTime
	return k.hop * (if n == 0 then 1 else k.second) * 4 * u * (1 - u)
end

-- A landing's strength 0..1 from the fall speed (studs/s, positive down) just before it.
function CritterHops.impact(fallSpeed: number): number
	local k = CritterHops.TUNING
	return math.clamp((fallSpeed - k.minFall) / (k.fullFall - k.minFall), 0, 1)
end

-- The landing squash `age` seconds after a landing of `impact`: (studs of dip, radians of
-- nod). It starts down and forward, springs past rest and settles to exactly 0 by landTime.
function CritterHops.land(age: number, impact: number, still: boolean?): (number, number)
	local k = CritterHops.TUNING
	if still or impact <= 0 or age < 0 or age >= k.landTime then
		return 0, 0
	end
	local u = age / k.landTime
	local spring = math.cos(2 * math.pi * k.wobble * u) * (1 - u) ^ 2
	return -k.dip * impact * spring, k.nod * impact * spring
end

return CritterHops
