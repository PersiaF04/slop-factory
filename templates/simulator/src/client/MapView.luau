--!strict
-- MapView (#1181, #1756 split): opens the Journey pill's zone map (ui/JourneyMap). The map is
-- built on the first open and rebuilt once the save's farthest zone (ZoneReach) moves, so it
-- lists ZoneMap.zones' window for that reach. `deps` are JourneyMap's, less zones/from/env/player.
local MapView = {}

function MapView.opener(env: any, mount: (any) -> any, deps: any, toggle: () -> ()): () -> ()
	local map: any, reach: any = nil, nil
	return function()
		local now = env.player:GetAttribute("ZoneReach")
		if map and reach ~= now then
			map.destroy() -- its player listeners too, not just the card
			map = nil
		end
		if not map then
			local d = table.clone(deps)
			d.zones, d.from = deps.map.zones(deps.config, now)
			d.env, d.player = env, env.player
			map, reach = mount(d), now
		end
		toggle()
	end
end

return MapView
