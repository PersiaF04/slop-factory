-- The Sky Obby is a real climb yet fair (#1756 playtest): every hop of every zone's built course
-- — main line, detour and shortcut — sits within a default running jump's carry at its rise,
-- under the jump's height, and the sections get meaner up to the chest.
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")
local World = require("../templates/simulator/src/server/World")
local ObbyWorld = require("../templates/simulator/src/server/ObbyWorld")

local HEIGHT = ObbyWorld.JUMP.power ^ 2 / (2 * ObbyWorld.JUMP.gravity) -- ~6.4 studs

-- How far a pad's edge reaches from its centre toward unit direction (ux, uz).
local function ext(part: any, ux: number, uz: number): number
	if part.Shape == roblox.Enum.PartType.Cylinder then
		return part.Size.Y / 2 -- a disc stood up: its diameter is Y/Z
	end
	local r, l = part.CFrame.RightVector, part.CFrame.LookVector
	return math.abs(ux * r.X + uz * r.Z) * part.Size.X / 2
		+ math.abs(ux * l.X + uz * l.Z) * part.Size.Z / 2
end

-- The edge-to-edge gap of a hop from `a` to `b`, its rise, and its share of the carry.
local function hop(a: any, b: any): (number, number, number)
	local pa, pb = a.CFrame.Position, b.CFrame.Position
	local dx, dz = pb.X - pa.X, pb.Z - pa.Z
	local d = math.sqrt(dx * dx + dz * dz)
	local gap = d - ext(a, dx / d, dz / d) - ext(b, -dx / d, -dz / d)
	local rise = pb.Y - pa.Y
	return gap, rise, gap / ObbyWorld.carry(math.max(rise, 0))
end

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
	local world = World.build(config, Rules, MapKit, roblox, nil)

	t.test("the carry is a default jump's: ~8 studs flat, none past its height", function()
		t.expect(math.abs(ObbyWorld.carry(0) - 8.15) < 0.05, `{ObbyWorld.carry(0)}`)
		t.expect(ObbyWorld.carry(HEIGHT + 0.1) == 0, "no carry over the jump's height")
	end)

	for _, zone in config.zones do
		local course = world.root.Zones[zone.id].SkyObby
		local function line(names: { string }, why: string, most: number)
			for i = 2, #names do
				local a, b = course[names[i - 1]], course[names[i]]
				local gap, rise, share = hop(a, b)
				local at = `{zone.id} {why} {a.Name}->{b.Name}`
				t.expect(rise > 0 and rise <= HEIGHT * 0.75, `{at}: rise {rise}`)
				t.expect(gap >= 1 and share <= most, `{at}: gap {gap} is {share} of the carry`)
			end
		end
		t.test(`{zone.id}: every hop is reachable, near the jump but not over`, function()
			local low, high, detour = {}, {}, { `Step{ObbyWorld.BRANCH}` }
			for k = 1, ObbyWorld.STEPS do -- Step11 -> Step12 is the detour's or the shortcut's
				table.insert(if k <= ObbyWorld.BRANCH then low else high, `Step{k}`)
			end
			for h = 1, ObbyWorld.HOPS do
				table.insert(detour, `Hop{h}`)
			end
			table.insert(detour, `Step{ObbyWorld.BRANCH + 1}`)
			line(low, "main", 0.9)
			line(high, "main", 0.9)
			line(detour, "detour", 0.9)
			local cut = { `Step{ObbyWorld.BRANCH}` }
			for n = 1, ObbyWorld.SHORTCUT do
				table.insert(cut, `Shortcut{n}`)
			end
			table.insert(cut, `Step{ObbyWorld.BRANCH + 1}`)
			line(cut, "shortcut", 0.95) -- the risky line runs closest to the limit
		end)

		t.test(`{zone.id}: sections get meaner and beams narrower to the top`, function()
			local function mean(n: number): number
				local sum, first = 0, (n - 1) * ObbyWorld.CHECK_EVERY + 1
				for k = math.max(first, 2), first + ObbyWorld.CHECK_EVERY - 1 do
					local _, _, share = hop(course[`Step{k - 1}`], course[`Step{k}`])
					sum += share
				end
				return sum
			end
			t.expect(mean(ObbyWorld.SECTIONS) > mean(2) * 1.4, "the last section's gaps are wider")
			local last = math.huge
			for n = ObbyWorld.BEAMS, ObbyWorld.SECTIONS do
				local beam = course[`Step{(n - 1) * ObbyWorld.CHECK_EVERY + 2}`]
				t.expect(beam.Size.X < last and beam.Size.X >= 1.8, `beam {n}: {beam.Size.X}`)
				last = beam.Size.X
			end
		end)
	end
end
