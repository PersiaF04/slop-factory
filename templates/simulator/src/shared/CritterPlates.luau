--!strict
-- CritterPlates (#1192, part of #1175): the pure rules behind the paper nameplates over the
-- critters following every player, and behind their follow motion. The server owns which
-- critters follow and stamps each one's level; the client only reads them to draw.
--
--   local level = CritterPlates.level(item)              -- server: stamped as the Level attribute
--   local x, y, z = CritterPlates.slot(2, 3)             -- server: the slot's follow offset
--   local shown = CritterPlates.pick(candidates, CritterPlates.cap(Device))
--   label.TextTransparency = CritterPlates.fade(distance)
--   attachment.Position = base + Vector3.yAxis * CritterPlates.bob(t, slot)
local CritterPlates = {}

CritterPlates.TEXT = table.freeze({ level = "Lv %d" })

-- The fused forms in upgrade order (Fuse.FORMS): each lifts a critter one level.
CritterPlates.FORMS = table.freeze({ "golden", "storm_charged" })

CritterPlates.TUNING = table.freeze({
	near = 22, -- studs from the camera: a plate is fully opaque inside this
	far = 48, -- and gone from here (BillboardGui.MaxDistance too)
	spacing = 4, -- studs between neighbouring slots
	height = 7, -- above the root
	behind = 5, -- and behind it
	bob = 0.45, -- studs of hover bob
	bobHz = 0.55, -- bobs a second
	phase = 1.9, -- radians between neighbouring slots, so a row never bobs in step
})

-- Plates on screen at once: a low-end phone keeps the fewest.
CritterPlates.CAP = table.freeze({ lowEnd = 3, phone = 5, default = 8 })

-- A save item's level: 1, +1 per fused form step, +1 for an enchant. Unknown forms count none.
function CritterPlates.level(item: any): number
	if type(item) ~= "table" then
		return 1
	end
	local form = table.find(CritterPlates.FORMS, item.form) or 0
	return 1 + form + (if type(item.enchant) == "string" then 1 else 0)
end

function CritterPlates.cap(device: any): number
	if device and device.lowEnd then
		return CritterPlates.CAP.lowEnd
	end
	return if device and device.smallScreen
		then CritterPlates.CAP.phone
		else CritterPlates.CAP.default
end

-- Slot `slot` of `count` following critters: (x, y, z) in the root's space, centred on it.
function CritterPlates.slot(slot: number, count: number): (number, number, number)
	local t = CritterPlates.TUNING
	return (slot - (count + 1) / 2) * t.spacing, t.height, t.behind
end

-- Plate transparency at `distance` studs: 0 inside `near`, 1 from `far`, smoothstep between.
function CritterPlates.fade(distance: number): number
	local t = CritterPlates.TUNING
	local x = math.clamp((distance - t.near) / (t.far - t.near), 0, 1)
	return x * x * (3 - 2 * x)
end

-- The slot's hover bob in studs at time `t`; 0 when motion is gated (reduced motion, Lite).
function CritterPlates.bob(t: number, slot: number, still: boolean?): number
	if still then
		return 0
	end
	local k = CritterPlates.TUNING
	return k.bob * math.sin(2 * math.pi * k.bobHz * t + slot * k.phase)
end

export type Candidate = { key: any, distance: number, mine: boolean?, order: number }

-- Which critters wear a plate: inside `far`, your own first, then nearest, then the order they
-- appeared (so two equal distances never swap plates frame to frame); at most `cap`.
function CritterPlates.pick(candidates: { Candidate }, cap: number): { any }
	local far = CritterPlates.TUNING.far
	local list = {}
	for _, c in candidates do
		if c.distance < far then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		if (a.mine == true) ~= (b.mine == true) then
			return a.mine == true
		elseif a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.order < b.order
	end)
	local out = {}
	for i = 1, math.min(cap, #list) do
		out[i] = list[i].key
	end
	return out
end

return table.freeze(CritterPlates)
