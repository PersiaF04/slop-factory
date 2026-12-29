--!strict
-- Patchwork Climb's course (#1756 O3, was World.build's #888 block): one zone's SkyObby, a
-- seeded spiral lap north of the zone's pad. Step1..Step{STEPS} are the checkpoints (the
-- Obby run counts them in order); every CHECK_EVERY-th wears a neon rim. Between Step{BRANCH}
-- and the next the easy line bulges out over Hop pads, and a harder Shortcut line of small,
-- far pads cuts the chord — both land on Step{BRANCH + 1}, so no checkpoint is skipped.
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
ObbyWorld.TURN = 0.26 -- radians per pad round the lap: ~9.4 studs between centres
ObbyWorld.RISE = { 3, 4.5 } -- studs up per hop: a default jump (7.2 high, 16 walk) clears
-- ~6.6 studs of gap 5 up; the main line's gaps stay under ~5.5, the Shortcut's near 6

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
	-- The main line: STEPS checkpoints plus HOPS detour slots, just over a lap, climbing.
	local slots = ObbyWorld.STEPS + ObbyWorld.HOPS
	local cx, cz, py = x, z + ObbyWorld.OFFSET, y + 2
	local steps, angle = {}, -math.pi / 2 - ObbyWorld.TURN -- k -> Step{k}'s centre
	for slot = 1, slots do
		local h = slot - ObbyWorld.BRANCH -- the detour's Hop{h}, 1..HOPS
		local hop = h >= 1 and h <= ObbyWorld.HOPS
		local bulge = if hop
			then ObbyWorld.BULGE * math.sin(math.pi * h / (ObbyWorld.HOPS + 1))
			else 0
		local r = ObbyWorld.RADIUS + (spin() - 0.5) * 4 + bulge
		angle += ObbyWorld.TURN * ObbyWorld.RADIUS / r -- the same arc spacing out on the bulge
		local rise = ObbyWorld.RISE
		py += if slot == 1 then 0 else rise[1] + spin() * (rise[2] - rise[1])
		local pos = v(cx + math.cos(angle) * r, py, cz + math.sin(angle) * r)
		local k = #steps + 1
		if hop then
			pad(`Hop{h}`, 7 + spin() * 3, pos, PASTELS[slot % 4 + 1])
			continue
		end
		local size = 5 + spin() * 4
		pad(`Step{k}`, size, pos, PASTELS[(k - 1) % #PASTELS + 1])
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
		pad(`Shortcut{n}`, 4, pos, palette.primary).Material = rbx.Enum.Material.Neon
	end
	local top = steps[ObbyWorld.STEPS]
	local chest = block(course, "ObbyChest", v(4, 3, 3), at(top + v(0, 2.5, 0)), palette.accent)
	chest:SetAttribute("Zone", zone.id)
	kit.label(chest, kit.rules.OBBY.label)
	return chest
end

return table.freeze(ObbyWorld)
