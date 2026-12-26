--!strict
-- The space layer (#977): where each `space` zone's floating island sits, derived only from
-- the spec's zone order so the server build, the client's sky swap and the tests all agree.
-- Islands rise in a golden-angle ring around the plaza column, BASE_Y studs and higher —
-- far above the ground map's tallest zone — so a player's height alone says which sky to show.

local Space = {}

Space.BASE_Y = 2000 -- first island's pad height; the ground map tops out near 300
Space.RADIUS = 500 -- ring radius around the plaza column
Space.GAP = 350 -- vertical gap between consecutive islands
Space.TURN = math.rad(137.5) -- golden angle: no two islands line up vertically
Space.REACH = 130 -- half the island's horizontal reach for Space.at

-- The islands in spec order: { zone = the spec row, index = its position in config.zones,
-- x, y, z = the pad's centre }.
function Space.islands(config: any): { any }
	local out = {}
	for index, zone in config.zones do
		if zone.space then
			local n = #out + 1
			local angle = n * Space.TURN
			table.insert(out, {
				zone = zone,
				index = index,
				x = Space.RADIUS * math.cos(angle),
				y = Space.BASE_Y + (n - 1) * Space.GAP,
				z = Space.RADIUS * math.sin(angle),
			})
		end
	end
	return out
end

-- The spec zone whose island `pos` is on or near (falling past one counts), or nil anywhere
-- else. The Moon's low-gravity override checks this per player, client-side.
function Space.at(config: any, pos: any): any?
	for _, island in Space.islands(config) do
		local dx, dz = pos.X - island.x, pos.Z - island.z
		if
			pos.Y > island.y - 80
			and pos.Y < island.y + 160
			and dx * dx + dz * dz < Space.REACH * Space.REACH
		then
			return island.zone
		end
	end
	return nil
end

-- In the space layer at all, for the starry Lighting and Sky swap. The hand-off height sits
-- below the first island so the swap is settled before the pad comes into view.
function Space.isHigh(y: number): boolean
	return y >= Space.BASE_Y - 100
end

return Space
