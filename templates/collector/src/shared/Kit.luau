--!strict
-- Collector map kit (#126): base pads in the theme's palette for a row of plots, and seeded
-- scenery around them that keeps every base and the walkway in front of the bases clear.
-- Pure data; the framework MapKit is passed in (ReplicatedStorage.Framework.MapKit in game).

local Rules = require("./Rules")

local Kit = {}
Kit.PROPS = { "candy_rock", "bouncy_shroom", "sock_tree", "jelly_bush" }
Kit.DEFAULT_THEME = { primary = "#ff922b", accent = "#74c0fc" }
Kit.PAD = { 60, 40 } -- base pad size (x, z)

function Kit.layout(config: any, MapKit: any, plots: number): any
	local palette = MapKit.palette(config.theme or Kit.DEFAULT_THEME)
	local pads, reserved = {}, {}
	for plot = 1, plots do
		local x, z = Rules.baseCenter(plot)
		table.insert(pads, { plot = plot, x = x, z = z })
		-- Keep each base and the walkway between bases (z = 30, where thieves run) clear.
		for dx = -30, 30, 15 do
			table.insert(reserved, { x + dx, z })
			table.insert(reserved, { x + dx, z - 30 })
		end
	end
	local lastX = Rules.baseCenter(plots)
	local centre = { lastX / 2, 45 }
	local size = lastX + 140
	local around = {}
	for _, point in reserved do
		table.insert(around, { point[1] - centre[1], point[2] - centre[2] })
	end
	local props = MapKit.scatter(
		MapKit.seed(config.slug or config.name),
		Kit.PROPS,
		6 * plots,
		size,
		around,
		22
	)
	for _, prop in props do
		prop.x += centre[1]
		prop.z += centre[2]
	end
	return {
		pads = pads,
		padColour = palette.accent,
		props = props,
		propColour = palette.primary,
		ground = { x = centre[1], z = centre[2], size = size, colour = palette.ground },
	}
end

return Kit
