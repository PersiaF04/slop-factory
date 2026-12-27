--!strict
-- Minimal PNG writer (8-bit RGB, zlib "stored" blocks, no compression library needed) and
-- original theme art: icons and thumbnails drawn from the spec's two theme colours.

local Png = {}

local CRC_TABLE = {}
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do
		c = if bit32.band(c, 1) == 1
			then bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
			else bit32.rshift(c, 1)
	end
	CRC_TABLE[n] = c
end

function Png.crc32(data: string): number
	local c = 0xFFFFFFFF
	for i = 1, #data do
		c = bit32.bxor(
			CRC_TABLE[bit32.band(bit32.bxor(c, string.byte(data, i)), 0xFF)],
			bit32.rshift(c, 8)
		)
	end
	return bit32.bxor(c, 0xFFFFFFFF)
end

local function adler32(data: string): number
	local a, b = 1, 0
	for i = 1, #data do
		a = (a + string.byte(data, i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end

local function chunk(kind: string, data: string): string
	return string.pack(">I4", #data) .. kind .. data .. string.pack(">I4", Png.crc32(kind .. data))
end

-- `pixel(x, y)` returns r, g, b in 0-255; x and y start at 0.
function Png.encode(
	width: number,
	height: number,
	pixel: (number, number) -> (number, number, number)
): string
	local raw = buffer.create((width * 3 + 1) * height)
	local at = 0
	for y = 0, height - 1 do
		buffer.writeu8(raw, at, 0) -- filter: none
		at += 1
		for x = 0, width - 1 do
			local r, g, b = pixel(x, y)
			buffer.writeu8(raw, at, r)
			buffer.writeu8(raw, at + 1, g)
			buffer.writeu8(raw, at + 2, b)
			at += 3
		end
	end
	local bytes = buffer.tostring(raw)
	local blocks = { "\120\1" }
	for start = 1, math.max(#bytes, 1), 65535 do
		local block = string.sub(bytes, start, start + 65534)
		local final = if start + 65535 > #bytes then 1 else 0
		table.insert(
			blocks,
			string.pack("<BI2I2", final, #block, bit32.bnot(#block) % 65536) .. block
		)
	end
	table.insert(blocks, string.pack(">I4", adler32(bytes)))
	return "\137PNG\r\n\26\n"
		.. chunk("IHDR", string.pack(">I4I4BBBBB", width, height, 8, 2, 0, 0, 0))
		.. chunk("IDAT", table.concat(blocks))
		.. chunk("IEND", "")
end

-- RGBA variant (colour type 6): `pixel(x, y)` returns r, g, b, a — for art with a torn or
-- die-cut silhouette that needs real transparency (the #1134 paper panel).
function Png.encodeAlpha(
	width: number,
	height: number,
	pixel: (number, number) -> (number, number, number, number)
): string
	local raw = buffer.create((width * 4 + 1) * height)
	local at = 0
	for y = 0, height - 1 do
		buffer.writeu8(raw, at, 0)
		at += 1
		for x = 0, width - 1 do
			local r, g, b, a = pixel(x, y)
			buffer.writeu8(raw, at, r)
			buffer.writeu8(raw, at + 1, g)
			buffer.writeu8(raw, at + 2, b)
			buffer.writeu8(raw, at + 3, a)
			at += 4
		end
	end
	local bytes = buffer.tostring(raw)
	local blocks = { "\120\1" }
	for start = 1, math.max(#bytes, 1), 65535 do
		local block = string.sub(bytes, start, start + 65534)
		local final = if start + 65535 > #bytes then 1 else 0
		table.insert(
			blocks,
			string.pack("<BI2I2", final, #block, bit32.bnot(#block) % 65536) .. block
		)
	end
	table.insert(blocks, string.pack(">I4", adler32(bytes)))
	return "\137PNG\r\n\26\n"
		.. chunk("IHDR", string.pack(">I4I4BBBBB", width, height, 8, 6, 0, 0, 0))
		.. chunk("IDAT", table.concat(blocks))
		.. chunk("IEND", "")
end

local function hex(color: string): (number, number, number)
	return tonumber(string.sub(color, 2, 3), 16) :: number,
		tonumber(string.sub(color, 4, 5), 16) :: number,
		tonumber(string.sub(color, 6, 7), 16) :: number
end

-- Theme art: a vertical gradient from primary to accent with a bright disc and ring,
-- shared by every game but coloured by its spec.
function Png.themeArt(width: number, height: number, primary: string, accent: string): string
	local r1, g1, b1 = hex(primary)
	local r2, g2, b2 = hex(accent)
	local cx, cy, radius = width / 2, height / 2, math.min(width, height) * 0.28
	return Png.encode(width, height, function(x, y)
		local t = y / math.max(height - 1, 1)
		local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
		if d < radius then
			return 255, 255, 255
		elseif d < radius * 1.18 then
			return r2, g2, b2
		end
		return math.floor(r1 + (r2 - r1) * t),
			math.floor(g1 + (g2 - g1) * t),
			math.floor(b1 + (b2 - b1) * t)
	end)
end

-- A torn edge's wobble at position t (0..1 along an edge); layered sines read as ripped
-- paper without a noise table. Deterministic so the art is reproducible.
local function jag(t: number, seed: number): number
	return math.sin(t * 23 + seed) * 6
		+ math.sin(t * 57 + seed * 2) * 4
		+ math.sin(t * 11 + seed * 3) * 7
end

-- The #1134 torn-paper panel: a paper sheet with a jagged alpha silhouette — ink where the
-- tear is, a kraft rim just inside, paper fill with faint fibre striations. The 48 px
-- border is the fixed 9-slice corner region (client/ui/PaperPanel.SLICE), so the torn band
-- (TORN px ± the jag amplitude 17) must stay inside it.
Png.TORN = 24
function Png.tornPaper(
	width: number,
	height: number,
	paper: string,
	kraft: string,
	ink: string
): string
	local pr, pg, pb = hex(paper)
	local kr, kg, kb = hex(kraft)
	local ir, ig, ib = hex(ink)
	local m = Png.TORN
	return Png.encodeAlpha(width, height, function(x, y)
		local top = m + jag(x / width, 1)
		local bottom = height - m - jag(x / width, 2)
		local left = m + jag(y / height, 3)
		local right = width - m - jag(y / height, 4)
		if y < top or y > bottom or x < left or x > right then
			return 0, 0, 0, 0 -- outside the torn sheet
		end
		local d = math.min(y - top, bottom - y, x - left, right - x)
		if d < 2.5 then
			return ir, ig, ib, 255 -- the inked tear itself
		elseif d < 10 then
			return kr, kg, kb, 255 -- shadowed kraft rim
		end
		local fibre = math.floor((math.sin(y * 0.9) + math.sin(y * 0.23 + 1.7)) * 2 + 0.5)
		return math.min(pr + fibre, 255), math.min(pg + fibre, 255), math.min(pb + fibre, 255), 255
	end)
end

-- The #1427 loader cloud: a torn-paper puff on a flat torn base, three lumps whose rims wobble
-- like ripped paper, with the same ink tear, kraft rim and fibred paper as tornPaper. Outside
-- the puff is transparent, so LoadingSky lays it straight over its sky.
Png.LUMPS = { { 0.3, 0.6, 0.3 }, { 0.52, 0.44, 0.38 }, { 0.74, 0.6, 0.28 } } -- x / w, y / h, r / h
Png.BASE = 0.86 -- the torn base line, as a share of the height
function Png.paperCloud(
	width: number,
	height: number,
	paper: string,
	kraft: string,
	ink: string
): string
	local pr, pg, pb = hex(paper)
	local kr, kg, kb = hex(kraft)
	local ir, ig, ib = hex(ink)
	return Png.encodeAlpha(width, height, function(x, y)
		local d = height * Png.BASE - jag(x / width, 5) * 0.5 - y -- inside the base when > 0
		local lump = -math.huge
		for i, l in Png.LUMPS do
			local dx, dy = x - l[1] * width, y - l[2] * height
			local rim = l[3] * height + jag((math.atan2(dy, dx) + math.pi) / (2 * math.pi), i) * 0.6
			lump = math.max(lump, rim - math.sqrt(dx * dx + dy * dy))
		end
		d = math.min(d, lump)
		if d < 0 then
			return 0, 0, 0, 0 -- the sky shows through
		elseif d < 2.5 then
			return ir, ig, ib, 255
		elseif d < 8 then
			return kr, kg, kb, 255
		end
		local fibre = math.floor((math.sin(y * 0.9) + math.sin(y * 0.23 + 1.7)) * 2 + 0.5)
		return math.min(pr + fibre, 255), math.min(pg + fibre, 255), math.min(pb + fibre, 255), 255
	end)
end

-- The Kite Rush icon (#1568): a patchwork paper kite with kraft spars and an inked edge, its
-- tail of bows looping down through a sky that fades from the theme's primary to pale, with
-- two torn-paper cloud puffs below. Square or wide; the kite sits on the centre line.
function Png.kiteArt(width: number, height: number, sky: string, kite: string, base: any): string
	local sr, sg, sb = hex(sky)
	local kr, kg, kb = hex(kite)
	local pr, pg, pb = hex(base.paper)
	local fr, fg, fb = hex(base.kraft)
	local ir, ig, ib = hex(base.ink)
	local s = math.min(width, height)
	local cx, cy, a, up, down = width / 2, height * 0.36, s * 0.25, s * 0.2, s * 0.32
	local tip, line = cy + down, math.max(s / 128, 2)
	local clouds = { { 0.14, 0.96, 0.13 }, { 0.26, 0.92, 0.09 }, { 0.86, 0.95, 0.14 } }
	return Png.encode(width, height, function(x, y)
		local u, v = (x - cx) / a, (y - cy) / (if y < cy then up else down)
		local inside = 1 - math.abs(u) - math.abs(v)
		if inside >= 0 then
			if inside * a < line * 1.5 then
				return ir, ig, ib -- the inked edge
			elseif math.abs(x - cx) < line or math.abs(y - cy) < line then
				return fr, fg, fb -- the kraft spars
			end
			return if u * v > 0 then kr else pr,
				if u * v > 0 then kg else pg,
				if u * v > 0 then kb else pb
		end
		local along = (y - tip) / s
		if along > 0 then
			local tailX = cx + math.sin(along * 14) * s * 0.07 - along * s * 0.3
			for i = 1, 3 do
				local by = tip + s * 0.09 * i
				local bx = cx + math.sin(0.09 * i * 14) * s * 0.07 - 0.09 * i * s * 0.3
				if math.abs(x - bx) + math.abs(y - by) * 2 < s * 0.045 then
					return kr, kg, kb -- a bow on the tail
				end
			end
			if math.abs(x - tailX) < line then
				return ir, ig, ib
			end
		end
		for i, c in clouds do
			local dx, dy = x - c[1] * width, y - c[2] * height
			local d = c[3] * s
				+ jag((math.atan2(dy, dx) + math.pi) / (2 * math.pi), i) * 0.5
				- math.sqrt(dx * dx + dy * dy)
			if d >= 0 then
				return if d < line then ir else pr,
					if d < line then ig else pg,
					if d < line then ib else pb
			end
		end
		local t = 0.55 * y / math.max(height - 1, 1) -- fades toward white
		return math.floor(sr + (255 - sr) * t),
			math.floor(sg + (255 - sg) * t),
			math.floor(sb + (255 - sb) * t)
	end)
end

return Png
