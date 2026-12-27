--!strict
-- ZoneSky (#1168): each Kite Rush island's own air and grade, light enough everywhere that colours
-- read on a phone. Indexes are the map's zone numbers (1_Meadow_Hub ...); the client eases toward
-- the island nearest the camera. Under the Patchwork Sky's storm each fused patch keeps its own
-- light, half its own and half the storm's (#1311), so the quilt shows instead of one wash.
local ZoneSky = {}

-- One island's look: air and horizon colours, density, haze, then the grade's tint and saturation.
local function look(air, horizon, density: number, haze: number, tint, saturation: number)
	return {
		air = air,
		horizon = horizon,
		density = density,
		haze = haze,
		tint = tint,
		saturation = saturation,
	}
end

ZoneSky.LOOKS = {
	look({ 214, 232, 255 }, { 255, 236, 200 }, 0.22, 1, { 255, 250, 240 }, 0.08), -- meadow hub: warm, clear
	look({ 200, 228, 255 }, { 170, 220, 255 }, 0.2, 0.6, { 240, 248, 255 }, 0.05), -- windy cliffs: crisp blue
	look({ 196, 204, 222 }, { 150, 160, 190 }, 0.32, 1.8, { 236, 240, 250 }, -0.05), -- storm peak: cool grey
	look({ 200, 238, 236 }, { 196, 170, 255 }, 0.26, 1.2, { 240, 255, 252 }, 0.12), -- crystal canopy: teal, violet
	look({ 255, 222, 206 }, { 255, 170, 130 }, 0.26, 1.4, { 255, 242, 232 }, 0.14), -- sunset reef: coral
	look({ 206, 236, 230 }, { 150, 255, 200 }, 0.24, 1, { 238, 250, 255 }, 0.1), -- aurora drift: cold green
	look({ 240, 214, 190 }, { 255, 160, 90 }, 0.3, 1.6, { 255, 242, 230 }, 0.06), -- thunder forge: amber smoke
	look({ 212, 210, 246 }, { 160, 150, 255 }, 0.24, 1.2, { 242, 240, 255 }, 0.1), -- starfall summit: indigo
}
-- The storm's air (Patchwork.SKY, server side) and how much of it each patch takes on.
ZoneSky.STORM = { air = { 214, 200, 255 }, horizon = { 170, 240, 200 }, density = 0.22, haze = 0.6 }
ZoneSky.SHARE = 0.5

-- An island's look under the storm: its air, horizon and haze halfway to the storm's; its own
-- grade (tint and saturation) unchanged, so each patch keeps its colour.
function ZoneSky.stormed(own: typeof(ZoneSky.LOOKS[1])): typeof(ZoneSky.LOOKS[1])
	local f, storm = ZoneSky.SHARE, ZoneSky.STORM
	local function mix(a: { number }, b: { number }): { number }
		return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
	end
	local blended = table.clone(own)
	blended.air, blended.horizon = mix(own.air, storm.air), mix(own.horizon, storm.horizon)
	blended.density = own.density + (storm.density - own.density) * f
	blended.haze = own.haze + (storm.haze - own.haze) * f
	return blended
end
ZoneSky.STORMED = {} -- each island's stormed look, made once so the client can compare them
for i, own in ZoneSky.LOOKS do
	ZoneSky.STORMED[i] = ZoneSky.stormed(own)
end
ZoneSky.EASE = 2.5 -- seconds to blend into a new island's look
ZoneSky.CHECK = 0.5 -- seconds between nearest-island checks

-- The zone number in a map island's name ("3_StormPeak" -> 3), or nil.
function ZoneSky.zone(name: string): number?
	return tonumber(string.match(name, "^(%d+)_"))
end

-- The look for the island nearest `at` among `islands` ({ zone, x, y, z }), the hub's if none;
-- its stormed look while `storm` (the Patchwork Sky) is up.
function ZoneSky.nearest(
	islands: { { zone: number, x: number, y: number, z: number } },
	at: any,
	storm: boolean?
): typeof(ZoneSky.LOOKS[1])
	local best, far = 1, math.huge
	for _, island in islands do
		local d = (island.x - at.X) ^ 2 + (island.y - at.Y) ^ 2 + (island.z - at.Z) ^ 2
		if d < far and ZoneSky.LOOKS[island.zone] then
			best, far = island.zone, d
		end
	end
	return (if storm then ZoneSky.STORMED else ZoneSky.LOOKS)[best]
end

return ZoneSky
