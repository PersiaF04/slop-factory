--!strict
-- Obby map kit (#126): seeded floating scenery beside the course, at each stage's height and
-- in the theme's palette, never inside the corridor players jump through. Pure data; the
-- framework MapKit is passed in (ReplicatedStorage.Framework.MapKit in game).

local Rules = require("./Rules")

local Kit = {}
Kit.PROPS = { "cloud_rock", "lantern_post", "crystal", "floating_tree" }
Kit.CORRIDOR = 24 -- half-width (studs) kept clear around the course centre line

function Kit.scenery(config: any, MapKit: any): any
	local length = #config.stages * Rules.STAGE_LENGTH
	local reserved = {}
	for z = 0, length, 8 do -- the corridor: centre-line points, cleared by the scatter radius
		table.insert(reserved, { 0, z - length / 2 })
	end
	local raw = MapKit.scatter(
		MapKit.seed(config.slug or config.name),
		Kit.PROPS,
		4 * #config.stages,
		length + 80,
		reserved,
		Kit.CORRIDOR
	)
	local props = {}
	for _, prop in raw do
		local z = prop.z + length / 2
		if z >= 0 and z <= length then
			local stage = math.clamp(math.floor(z / Rules.STAGE_LENGTH) + 1, 1, #config.stages)
			prop.z, prop.y = z, Rules.origin(stage)[2] - 6
			table.insert(props, prop)
		end
	end
	return { props = props, colours = MapKit.palette(config.theme) }
end

return Kit
