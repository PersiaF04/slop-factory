--!strict
-- Tower defence map kit (#126): the playable layout built from the spec. Ground and path in
-- the theme's palette, a pad per build spot, and seeded scenery that keeps clear of the path
-- and the spots, so every game gets its own map without hand-building one. Pure data; the
-- framework MapKit is passed in (ReplicatedStorage.Framework.MapKit in game).

local Rules = require("./Rules")

local Kit = {}
Kit.PROPS = { "boulder", "mushroom", "fern", "stump" }
Kit.DEFAULT_THEME = { primary = "#2f9e44", accent = "#fab005" }

function Kit.layout(config: any, MapKit: any): any
	local palette = MapKit.palette(config.theme or Kit.DEFAULT_THEME)
	local length = Rules.pathLength(config.map.path)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local tiles, reserved = {}, {}
	for distance = 0, length, 4 do
		local x, z = Rules.pointAt(config.map.path, distance)
		table.insert(tiles, { x, z })
		table.insert(reserved, { x, z })
		minX, maxX, minZ, maxZ =
			math.min(minX, x), math.max(maxX, x), math.min(minZ, z), math.max(maxZ, z)
	end
	for _, spot in config.map.spots do
		table.insert(reserved, spot)
	end
	local size = math.max(maxX - minX, maxZ - minZ) + 60
	local centre = { (minX + maxX) / 2, (minZ + maxZ) / 2 }
	local local_ = {}
	for _, point in reserved do -- scatter works around 0, 0
		table.insert(local_, { point[1] - centre[1], point[2] - centre[2] })
	end
	local props =
		MapKit.scatter(MapKit.seed(config.slug or config.name), Kit.PROPS, 24, size, local_, 8)
	for _, prop in props do
		prop.x += centre[1]
		prop.z += centre[2]
	end
	return {
		ground = { x = centre[1], z = centre[2], size = size, colour = palette.ground },
		path = { tiles = tiles, colour = palette.light },
		spots = { points = config.map.spots, colour = palette.accent },
		props = props,
		propColour = palette.primary,
	}
end

return Kit
