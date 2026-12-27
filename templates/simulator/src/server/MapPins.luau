--!strict
-- MapPins (#1200): the server half of the HUD's minimap. `publish` writes each zone pad once at
-- start as a workspace attribute, MapZone_<id> = (x, half width, z), so the map draws zone
-- borders even while StreamingEnabled holds the pads out. `shown` logs MiniMapShown the first
-- time a player's client shows the map this session, valued at its look (1 card, 2 strip); later
-- intents log nothing and `leave` forgets the player. It grants nothing and trusts no position.
--
--   MapPins.publish(world.pads, workspace, Vector3)
--   local pins = MapPins.new(analytics)
--   remote("MiniMapShown", { "enum(card|strip)" }, pins.shown)
--   Players.PlayerRemoving:Connect(pins.leave)
local MapPins = {}

MapPins.LOOKS = table.freeze({ "card", "strip" }) -- MiniMapShown's value is the place here

function MapPins.publish(pads: { [string]: any }, into: any, Vector3: any)
	for id, pad in pads do
		local at = pad.CFrame.Position
		into:SetAttribute(`MapZone_{id}`, Vector3.new(at.X, pad.Size.X / 2, at.Z))
	end
end

function MapPins.new(analytics: any)
	local seen: { [any]: boolean } = {}
	local self = {}

	-- One MiniMapShown intent; true when it was logged.
	function self.shown(player: any, _data: any, look: string): boolean
		local place = table.find(MapPins.LOOKS, look)
		if not place or seen[player] then
			return false
		end
		seen[player] = true
		analytics.custom(player, "MiniMapShown", place)
		return true
	end

	function self.leave(player: any)
		seen[player] = nil
	end

	return self
end

return table.freeze(MapPins)
