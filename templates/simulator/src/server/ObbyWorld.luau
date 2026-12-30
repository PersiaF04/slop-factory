--!strict
-- Patchwork Climb's course (#1756 O3, was World.build's #888 block): one zone's SkyObby, a
-- seeded spiral lap north of the zone's pad. Step1..Step{STEPS} are the checkpoints (the
-- Obby run counts them in order); every CHECK_EVERY-th wears a neon rim. Between Step{BRANCH}
-- and the next the easy line bulges out over close Hop pads, and a harder Shortcut line of
-- small pads cuts the chord at near a full jump (tests/ObbyReach.spec checks every hop) — both land on Step{BRANCH + 1}, so no checkpoint is skipped.
-- The chest on the top step pays (Rules.OBBY). `kit` is World.build's own part makers.
local ObbyWorld = {}

ObbyWorld.STEPS = 21 -- checkpoints: 3x the old 7-step course
ObbyWorld.CHECK_EVERY = 3 -- a neon rim marks Step3, Step6, ... Step21
ObbyWorld.BRANCH = 11 -- the shortcut leaves Step11 and rejoins at Step12
ObbyWorld.HOPS = 4 -- easy pads on the detour's outward bulge
ObbyWorld.SHORTCUT = 3 -- small pads on the shorter straight chord, farther apart
ObbyWorld.RADIUS = 36 -- the lap's radius; its centre sits OFFSET north of the pad's middle,
ObbyWorld.OFFSET = 82 -- so Step1 is a short hop off the pad's north edge
ObbyWorld.BULGE = 8 -- how far the detour's middle swings outside the lap
-- Harder climb (#1756 playtest): pads are spaced by the gap, not a fixed turn. Each rim closes
-- a section of CHECK_EVERY steps; its tune eases from EASY (Step1..3) to HARD (Step19..21):
-- the gap as a share of a default running jump's carry at that rise, the pad's width, the
-- rise, and the beams' width (a section's middle step is a beam from section BEAMS on).
ObbyWorld.SECTIONS = ObbyWorld.STEPS // ObbyWorld.CHECK_EVERY
ObbyWorld.JUMP = { walk = 16, power = 50, gravity = 196.2 } -- the lower Roblox default jump
ObbyWorld.EASY = { gap = 0.45, size = 8, rise = 2, beam = 3.2 } :: { [string]: number }
ObbyWorld.HARD = { gap = 0.85, size = 4.5, rise = 4.4, beam = 1.8 } :: { [string]: number }
ObbyWorld.BEAMS = 3
ObbyWorld.BEAM = 10 -- a beam's length along the line

-- Studs a running jump carries while landing `rise` higher (0 past the jump's height).
function ObbyWorld.carry(rise: number): number
	local j = ObbyWorld.JUMP
	local d = j.power * j.power - 2 * j.gravity * rise
	return if d < 0 then 0 else j.walk * (j.power + math.sqrt(d)) / j.gravity
end

-- Section `n`'s tune (1..SECTIONS), eased from EASY to HARD.
function ObbyWorld.tune(n: number): { gap: number, size: number, rise: number, beam: number }
	local f, a, b = (n - 1) / (ObbyWorld.SECTIONS - 1), ObbyWorld.EASY, ObbyWorld.HARD
	local function mix(x: number, y: number): number
		return x + (y - x) * f
	end
	return {
		gap = mix(a.gap, b.gap),
		size = mix(a.size, b.size),
		rise = mix(a.rise, b.rise),
		beam = mix(a.beam, b.beam),
	}
end

local GOLD = { 255, 214, 90 } -- the checkpoint rims' neon
local PASTELS = { { 255, 182, 193 }, { 176, 224, 230 }, { 255, 218, 185 }, { 221, 255, 196 } }

function ObbyWorld.build(kit: any, area: any, zone: any, x: number, y: number, z: number): any
	local rbx, block, palette = kit.rbx, kit.block, kit.palette
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local spin = kit.MapKit.random(kit.MapKit.seed(`{kit.slug}/{zone.id}/obby`))
	local course = kit.model("SkyObby", area)
	local flat = rbx.CFrame.Angles(0, 0, math.rad(90)) -- a cylinder lies on X; stand it up
	local function pad(name: string, size: number, pos: any, rgb: { number }): any
		if kit.arcade then -- (#974) pastel cloud discs with flat tops
			local puff = block(course, name, v(1.5, size, size), at(pos) * flat, rgb)
			puff.Shape = rbx.Enum.PartType.Cylinder
			return puff
		end
		return block(course, name, v(size, 1.5, size), at(pos), palette.accent)
	end
	-- The main line: STEPS checkpoints plus HOPS detour slots, just over a lap, climbing. Each
	-- pad's angle puts its edge `gap` past the last one's (law of cosines across both radii).
	local slots = ObbyWorld.STEPS + ObbyWorld.HOPS
	local cx, cz, py = x, z + ObbyWorld.OFFSET, y + 2
	local steps, angle, lastR, lastExt = {}, -math.pi / 2, ObbyWorld.RADIUS, 0
	for slot = 1, slots do
		local h = slot - ObbyWorld.BRANCH -- the detour's Hop{h}, 1..HOPS
		local hop = h >= 1 and h <= ObbyWorld.HOPS
		local k = #steps + 1
		local tune = ObbyWorld.tune(math.ceil(k / ObbyWorld.CHECK_EVERY))
		local r = ObbyWorld.RADIUS
			+ (if hop then ObbyWorld.BULGE * math.sin(math.pi * h / (ObbyWorld.HOPS + 1)) else 0)
		local beam = not hop
			and k % ObbyWorld.CHECK_EVERY == 2
			and k > ObbyWorld.CHECK_EVERY * (ObbyWorld.BEAMS - 1)
		local size = if hop then 6 + spin() else tune.size + (spin() - 0.5)
		local ext = if beam then ObbyWorld.BEAM / 2 else size / 2
		if slot > 1 then
			local rise = tune.rise + (spin() - 0.5) * 0.6
			local share = (tune.gap + (spin() - 0.5) * 0.06) * (if hop then 0.6 else 1)
			local d = lastExt + share * ObbyWorld.carry(rise) + ext
			angle += math.acos(math.clamp((lastR * lastR + r * r - d * d) / (2 * lastR * r), -1, 1))
			py += rise
		end
		lastR, lastExt = r, ext
		local pos = v(cx + math.cos(angle) * r, py, cz + math.sin(angle) * r)
		if hop then
			pad(`Hop{h}`, size, pos, PASTELS[slot % 4 + 1])
			continue
		end
		local rgb = PASTELS[(k - 1) % #PASTELS + 1]
		if beam then -- a plank along the lap: its long side is the line
			local cf = at(pos) * rbx.CFrame.Angles(0, math.pi - angle, 0)
			block(course, `Step{k}`, v(tune.beam, 1.5, ObbyWorld.BEAM), cf, rgb)
		else
			pad(`Step{k}`, size, pos, rgb)
		end
		steps[k] = pos
		if k % ObbyWorld.CHECK_EVERY == 0 then -- the checkpoint rim, seen from below
			local rim =
				block(course, `Rim{k}`, v(0.4, size + 2.5, size + 2.5), at(pos) * flat, GOLD)
			rim.Shape, rim.Material = rbx.Enum.PartType.Cylinder, rbx.Enum.Material.Neon
			rim.CanCollide, rim.CanTouch, rim.CanQuery = false, false, false
		end
	end
	-- The shortcut: small pads on the chord from Step{BRANCH} to the next step.
	local from, to = steps[ObbyWorld.BRANCH], steps[ObbyWorld.BRANCH + 1]
	for n = 1, ObbyWorld.SHORTCUT do
		local pos = from:Lerp(to, n / (ObbyWorld.SHORTCUT + 1))
		pad(`Shortcut{n}`, 5, pos, palette.primary).Material = rbx.Enum.Material.Neon
	end
	local top = steps[ObbyWorld.STEPS]
	local chest = block(course, "ObbyChest", v(4, 3, 3), at(top + v(0, 2.5, 0)), palette.accent)
	chest:SetAttribute("Zone", zone.id)
	kit.label(chest, kit.rules.OBBY.label)
	return chest
end

return table.freeze(ObbyWorld)
