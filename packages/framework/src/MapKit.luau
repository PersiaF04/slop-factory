--!strict
-- Seeded map kits (#126): every game gets its own scenery from its spec instead of a
-- hand-built map. The seed comes from the game's slug, so a game's map is stable across
-- builds while two games never share one. Pure: returns plain data the template builds.

local MapKit = {}

-- A stable seed from a string (polynomial hash, exact in doubles: every step stays < 2^37).
function MapKit.seed(text: string): number
	local hash = 7
	for i = 1, #text do
		hash = (hash * 31 + string.byte(text, i)) % 2147483647
	end
	return hash
end

-- A small deterministic RNG (Park-Miller); `next()` returns [0, 1).
function MapKit.random(seed: number): () -> number
	local state = math.max(seed % 2147483647, 1)
	return function()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- Palette from the spec's theme: ground, accent and a lighter and darker shade of primary.
function MapKit.palette(theme: { primary: string, accent: string }): { [string]: { number } }
	local function rgb(hex: string, factor: number): { number }
		local out = {}
		for i = 0, 2 do
			local channel = tonumber(string.sub(hex, 2 + i * 2, 3 + i * 2), 16) :: number
			table.insert(out, math.clamp(math.floor(channel * factor), 0, 255))
		end
		return out
	end
	return {
		ground = rgb(theme.primary, 0.55),
		primary = rgb(theme.primary, 1),
		light = rgb(theme.primary, 1.25),
		accent = rgb(theme.accent, 1),
	}
end

-- Scatters `count` props from `props` (names) over a size x size area centred on 0, keeping
-- `clearance` studs away from every reserved point (paths, spawns, build spots) and from each
-- other. Returns { prop, x, z, rotation, scale } in a stable order.
function MapKit.scatter(
	seed: number,
	props: { string },
	count: number,
	size: number,
	reserved: { { number } },
	clearance: number
): { any }
	local random = MapKit.random(seed)
	local placed: { any } = {}
	local function clear(x: number, z: number): boolean
		for _, point in reserved do
			if (point[1] - x) ^ 2 + (point[2] - z) ^ 2 < clearance ^ 2 then
				return false
			end
		end
		for _, other in placed do
			if (other.x - x) ^ 2 + (other.z - z) ^ 2 < clearance ^ 2 then
				return false
			end
		end
		return true
	end
	for _ = 1, count * 20 do
		if #placed >= count then
			break
		end
		local x, z = (random() - 0.5) * size, (random() - 0.5) * size
		local prop = props[math.floor(random() * #props) + 1]
		local rotation, scale = math.floor(random() * 360), 0.8 + random() * 0.4
		if clear(x, z) then
			table.insert(placed, { prop = prop, x = x, z = z, rotation = rotation, scale = scale })
		end
	end
	return placed
end

return MapKit
