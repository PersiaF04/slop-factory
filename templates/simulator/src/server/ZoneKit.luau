--!strict
-- ZoneKit (#1756): a generated zone's themed set dressing, from the map's existing props. Its
-- kit is its biome's spec `scenery`, then its tint's (World.SCENERY_KINDS), or World's plain
-- prop for a spec zone with none. plan() scatters COUNT props on the island from the zone's id
-- alone, so zone n always wears the same dressing; World.build's builders (`dress`) stand them.
local World = require("./World")

local ZoneKit = {}

ZoneKit.COUNT = 8 -- props per island: at most 5 parts each, so a landmark stays under 150
ZoneKit.SCALE = { zone = 1.2, landmark = 1.6 } -- times MapKit.scatter's 0.8-1.2
ZoneKit.CLEAR = 14 -- studs between props, and from the landing, gate and egg pedestal
ZoneKit.RIM = 10 -- studs every prop stays inside the grass disc's edge

-- The prop kinds a zone's kit draws from: its biome's first, then its tint's not yet in.
function ZoneKit.kinds(config: any, zone: any): { string }
	local kinds = {}
	for _, id in { zone.biome, zone.tint } do
		for index, spec in config.zones do
			local own = spec.scenery or { World.PROPS[(index - 1) % #World.PROPS + 1] }
			for _, kind in if spec.id == id then own else {} do
				if not table.find(kinds, kind) then
					table.insert(kinds, kind)
				end
			end
		end
	end
	return kinds
end

export type Prop = { prop: string, x: number, z: number, rotation: number, scale: number }

-- The props on zone's island of grass radius `radius`: offsets from its centre, clear of
-- `reserved` ({ { x, z } } offsets: the landing, the gate, the pedestal) and of each other.
function ZoneKit.plan(config: any, zone: any, MapKit: any, radius: number, reserved: any): { Prop }
	local kind = if zone.landmark then "landmark" else "zone"
	local side = (radius - ZoneKit.RIM) * math.sqrt(2) -- the scatter's square fits the disc
	local seed = MapKit.seed(`{config.slug or config.name}/{zone.id}/kit`)
	local kinds = ZoneKit.kinds(config, zone)
	local props = MapKit.scatter(seed, kinds, ZoneKit.COUNT, side, reserved, ZoneKit.CLEAR)
	for _, prop in props do
		prop.scale *= ZoneKit.SCALE[kind]
	end
	return props
end

return table.freeze(ZoneKit)
