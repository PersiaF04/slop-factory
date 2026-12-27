--!strict
-- Meadow (#1217, part of #1175): the pure rules behind the meadow sway. The grass tufts and
-- flowers in a map's GroundDetail lean down the prevailing wind, and a gust front rolls across
-- them. Only the nearest few hundred move: none on a low-end phone, and none under reduced
-- motion or Effects: Lite.
--
--   local cap = Meadow.budget(Device.read(fps))
--   cells[Meadow.cell(x, z)][part] = true                   -- the stalks indexed as they stream
--   local angle = Meadow.bend(x, z, t)                     -- radians down the wind
--   local foot = rest.Position - rest.UpVector * Meadow.drop(part.Name, part.Size.Y)
local Meadow = {}

-- The parts that sway: tufts and stems bend from their foot, a bloom from its stem's foot.
Meadow.NAMES = table.freeze({ Tuft = true, Stem = true, Bloom = true })
Meadow.PARENT = "GroundDetail" -- the model the map keeps them in
Meadow.BLOOM = 2.375 -- studs from a bloom's centre down to its stem's foot (the map's flowers)
Meadow.WIND = table.freeze({ x = 0.944, z = 0.330 }) -- WindMotes' prevailing wind, unit, flat

Meadow.TUNING = table.freeze({
	radius = 60, -- studs around the camera's focus that sway
	lean = 3, -- degrees every stalk leans at rest in the breeze
	gust = 10, -- more degrees under the gust front's crest
	front = 45, -- studs between gust fronts
	speed = 16, -- studs a second they roll down the wind
	flutter = 2, -- degrees of each stalk's own quick flutter
	flutterHz = 1.2,
	cell = 30, -- studs a side of the hash cells stalks are indexed in
	pick = 0.5, -- seconds between picks of the nearest stalks
	hz = 30, -- sway updates a second
})

Meadow.BUDGET = table.freeze({ lowEnd = 0, phone = 160, default = 360 })

-- Stalks that sway at once: none on a low-end device.
function Meadow.budget(device: any): number
	if device and device.lowEnd then
		return Meadow.BUDGET.lowEnd
	end
	return if device and device.smallScreen then Meadow.BUDGET.phone else Meadow.BUDGET.default
end

-- Studs from a part's centre down to the point it bends from.
function Meadow.drop(name: string, height: number): number
	return if name == "Bloom" then Meadow.BLOOM else height / 2
end

-- The lean in radians down the wind of the stalk standing at (x, z), at time `t`. A stem and
-- its bloom share (x, z), so they bend as one.
function Meadow.bend(x: number, z: number, t: number, still: boolean?): number
	if still then
		return 0
	end
	local k, w = Meadow.TUNING, Meadow.WIND
	local along = x * w.x + z * w.z
	local crest = 0.5 + 0.5 * math.sin(2 * math.pi * (along - k.speed * t) / k.front)
	local own = math.sin(2 * math.pi * k.flutterHz * t + x * 0.9 + z * 1.3)
	return math.rad(k.lean + k.gust * crest * crest + k.flutter * own)
end

-- The hash cell of the point (x, z): stalks are indexed by cell so a pick reads a few cells.
function Meadow.cell(x: number, z: number): number
	local size = Meadow.TUNING.cell
	return (math.floor(x / size) + 32768) * 65536 + math.floor(z / size) + 32768
end

return Meadow
