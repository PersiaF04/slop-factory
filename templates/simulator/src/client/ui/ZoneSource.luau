--!strict
-- ZoneSource (#1756 U-ZONES): client adapter over shared/ZoneGen + virtualisation/band maths.
local ZoneSource = { BAND = 5, SPAN = 8, MAX = 500 }
ZoneSource.TINTS = table.freeze({ "sky", "buy", "premium", "kraft", "skyDeep" })
ZoneSource.TEXT = table.freeze({ fallback = "Sky Zone %d", band = "Band %d" })
local req: any, gen: any, loaded = require, nil, false
local function getGen(): any
	if not loaded then
		local ok, m = pcall(function(): any
			local s = game and game:GetService("ReplicatedStorage"):FindFirstChild("Simulator")
			local z = s and s:FindFirstChild("ZoneGen")
			return if game then (z and req(z)) else req("../../shared/ZoneGen")
		end)
		gen, loaded = if ok then m else nil, true
	end
	return gen
end
function ZoneSource.use(o: any?)
	gen, loaded = o, o ~= nil
end
function ZoneSource.band(n: number): number
	return (math.max(1, math.floor(n)) - 1) // 5 + 1
end
function ZoneSource.zone(n: number, cfg: any?): any
	local zs = if cfg and cfg.zones then cfg.zones else {}
	local g = not zs[n] and getGen()
	local z = zs[n] or (g and g.zone and cfg and g.zone(cfg, n))
	if z then
		return z
	end
	local b = if #zs > 0 then math.max(zs[#zs].cost or 1000, 1000) else 1000
	local f = math.floor(b * 10 ^ math.min((n - #zs) * 0.45, 280))
	local nm = if g and g.name then g.name(n) else string.format(ZoneSource.TEXT.fallback, n)
	local c = if g and g.cost then g.cost(n) else f
	return { id = `z{n}`, n = n, name = nm, cost = c, bonus = math.max(n - 1, 0), rebirths = 0 }
end
function ZoneSource.name(n: number, cfg: any?): string
	return ZoneSource.zone(n, cfg).name
end
function ZoneSource.cost(n: number, cfg: any?): number
	return ZoneSource.zone(n, cfg).cost
end
function ZoneSource.landmark(n: number, cfg: any?): string?
	local g, d =
		getGen(),
		if n >= 1 and (n - 1) % 5 == 0
			then string.format(ZoneSource.TEXT.band, ZoneSource.band(n))
			else nil
	local z = g and g.zone and cfg and g.zone(cfg, n)
	return if g and g.landmark then g.landmark(n) elseif z and z.landmark then z.name else d
end
function ZoneSource.byId(id: any, cfg: any?): any?
	local n = tonumber(if type(id) == "string" then string.match(id, "^z(%d+)$") else nil)
	return if n and n >= 1 and n <= 500 then ZoneSource.zone(n, cfg) else nil
end
function ZoneSource.window(c: number, lo: number, hi: number, span: number?): (number, number)
	local h, m = span or 8, math.clamp(math.floor(c + 0.5), lo, hi)
	return math.max(lo, m - h), if lo > hi then lo - 1 else math.min(hi, m + h)
end
function ZoneSource.centreZone(f: number, n: number, r: number, p: number): number
	return math.clamp(math.floor(n - (f * ((n - 1) * r + 2 * p) - p) / r + 0.5), 1, n)
end
function ZoneSource.point(i: number, n: number, a: number, r: number, p: number)
	local x = math.clamp(0.5 + math.sin(i * 1.7) * 0.22 + math.sin(i * 3.13) * 0.08, 0.2, 0.8)
	return { x = x, y = (p + (n - i) * r) / a }
end
function ZoneSource.bandY(b: number, n: number, a: number, r: number, p: number): number
	return (p + (n - math.min(b * 5, n) - 0.5) * r) / a
end
return table.freeze(ZoneSource)
