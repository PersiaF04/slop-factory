--!strict
-- Sky bands (#1142, change 11 of #1131): the altitude bands a player crosses on the way up, one
-- per spec zone, read from height alone. Ground zones step up STEP_Y studs a zone from the plaza
-- (the server's World.STEP.y), shifted with the world by spec world.arcade; space zones sit on
-- Space's island ring, the first one starting where Space.isHigh turns the sky starry. Pure: the
-- client's zone transition asks which band the root is in, for the title card and sky grade.
local Space = require("./Space")
local Theme = require("./Theme")

local SkyBands = {}

SkyBands.STEP_Y = 30 -- studs a ground zone sits above the last (World.STEP.y; a spec pins it)
SkyBands.HYSTERESIS = 6 -- studs past an edge before the band flips, so a ramp never flickers
SkyBands.FEET_PER_STUD = 100 -- the title card's altitude: flavour, rounded to FEET_ROUND
SkyBands.FEET_ROUND = 500
SkyBands.TEXT = table.freeze({ feet = "%s ft", ground = "Ground level" })

export type Band = { zone: any, floor: number, feet: number, space: boolean }

local function feet(studs: number): number
	local f = studs * SkyBands.FEET_PER_STUD
	return math.floor(f / SkyBands.FEET_ROUND + 0.5) * SkyBands.FEET_ROUND
end

-- The bands low to high. A band runs from its floor up to the next band's floor; the first
-- has no floor at all (-math.huge), so every height is in some band.
function SkyBands.list(config: any): { Band }
	local arcade = config.world and config.world.arcade
	local shift = if arcade then arcade.y else 0
	local out: { Band } = {}
	for index, zone in config.zones do
		if not zone.space then
			local rise = (index - 1) * SkyBands.STEP_Y
			local floor = if #out == 0 then -math.huge else shift + rise - SkyBands.STEP_Y / 2
			table.insert(out, { zone = zone, floor = floor, feet = feet(rise), space = false })
		end
	end
	for n, island in Space.islands(config) do
		-- The first island's band opens with the starry sky (Space.isHigh, unshifted).
		local floor = if n == 1 then Space.BASE_Y - 100 else shift + island.y - Space.GAP / 2
		table.insert(
			out,
			{ zone = island.zone, floor = floor, feet = feet(island.y), space = true }
		)
	end
	return out
end

-- The band index for height `y`. With `current` (the band the player is shown) the edge has
-- HYSTERESIS: climbing needs y a little past the next floor, falling a little below this one.
function SkyBands.at(bands: { Band }, y: number, current: number?): number
	local raw = 1
	for i, band in bands do
		if y >= band.floor then
			raw = i
		end
	end
	local cur: number = current or raw
	local h = SkyBands.HYSTERESIS
	while raw > cur and y < bands[raw].floor + h do
		raw -= 1
	end
	while raw < cur and y >= bands[raw + 1].floor - h do
		raw += 1
	end
	return raw
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- The title card's two lines: the zone's spec name (localized from the spec) and its altitude.
function SkyBands.card(band: Band): (string, string)
	local line = if band.feet <= 0
		then SkyBands.TEXT.ground
		else string.format(SkyBands.TEXT.feet, commas(band.feet))
	return band.zone.name, line
end

export type Grade = { tint: string, weight: number, density: number }

-- How far band `i` grades the sky away from the place's own look: the ground bands deepen
-- toward Theme skyDeep as they climb; the space bands run night blue to ink black. `weight`
-- is the mix toward `tint` (0 keeps the place's look), `density` scales Atmosphere.Density.
function SkyBands.grade(bands: { Band }, i: number): Grade
	local tokens, band = Theme.base, bands[i]
	local ground, space = 0, 0
	for _, b in bands do
		if b.space then
			space += 1
		else
			ground += 1
		end
	end
	if not band.space then
		local t = if ground > 1 then (i - 1) / (ground - 1) else 0
		return { tint = tokens.skyDeep, weight = 0.45 * t, density = 1 - 0.4 * t }
	end
	local s = if space > 1 then (i - ground - 1) / (space - 1) else 1
	return { tint = Theme.mix(tokens.skyDeep, tokens.ink, s), weight = 0.6 + 0.4 * s, density = 0.3 }
end

return table.freeze(SkyBands)
