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
	local blocks = { "\x78\x01" }
	for start = 1, math.max(#bytes, 1), 65535 do
		local block = string.sub(bytes, start, start + 65534)
		local final = if start + 65535 > #bytes then 1 else 0
		table.insert(
			blocks,
			string.pack("<BI2I2", final, #block, bit32.bnot(#block) % 65536) .. block
		)
	end
	table.insert(blocks, string.pack(">I4", adler32(bytes)))
	return "\x89PNG\r\n\x1a\n"
		.. chunk("IHDR", string.pack(">I4I4BBBBB", width, height, 8, 2, 0, 0, 0))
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

return Png
