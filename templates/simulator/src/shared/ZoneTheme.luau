--!strict
-- ZoneTheme (#1214, part of #1175): the HUD's accents follow the zone the player is in. The
-- first ground zones take the meadow, cliff and storm hues; higher ground zones dusk from
-- storm toward space; space zones run space indigo toward ink. Pure: client/ui/ZoneHud
-- cross-fades the HUD to ZoneTheme.tokens on a zone change.
--
--   local tokens = ZoneTheme.tokens(Config, player:GetAttribute("Zone"))
--   bar.BackgroundColor3 = Color3.fromHex(tokens.skyDeep)
local Theme = require("./Theme")

local ZoneTheme = {}

ZoneTheme.DUSK = 0.4 -- how far the last space zone darkens toward ink

local function split(config: any): ({ string }, { string })
	local ground, space = {}, {}
	for _, zone in config.zones do
		table.insert(if zone.space then space else ground, zone.id)
	end
	return ground, space
end

-- The zone's hue; an unknown or nil zone (the hub, a fresh join) is the first zone's.
function ZoneTheme.hue(config: any, zoneId: string?): string
	local H = Theme.zoneHue
	local ground, space = split(config)
	local g = zoneId and table.find(ground, zoneId)
	local s = zoneId and table.find(space, zoneId)
	if s then
		return Theme.mix(
			H.space,
			Theme.base.ink,
			if #space > 1 then ZoneTheme.DUSK * (s - 1) / (#space - 1) else 0
		)
	elseif g and g > 3 then
		-- Above the storm the ground zones walk toward space, never reaching it.
		return Theme.mix(H.storm, H.space, (g - 3) / (#ground - 2))
	end
	return ({ H.meadow, H.cliff, H.storm })[g or 1]
end

function ZoneTheme.tokens(config: any, zoneId: string?): Theme.Tokens
	return Theme.zone(Theme.base, ZoneTheme.hue(config, zoneId))
end

return table.freeze(ZoneTheme)
