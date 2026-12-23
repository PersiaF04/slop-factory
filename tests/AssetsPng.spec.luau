local Png = require("../tools/factory/assets/png")

-- Reads the pixel back out of our own stored-block PNG.
local function pixelAt(png, width, x, y)
	local length = string.unpack(">I4", png, 34)
	local idat = string.sub(png, 42, 41 + length)
	local raw, at = {}, 3
	while at < #idat - 4 do
		local final, size = string.unpack("<BI2", idat, at)
		table.insert(raw, string.sub(idat, at + 5, at + 4 + size))
		at += 5 + size
		if final == 1 then
			break
		end
	end
	local bytes = table.concat(raw)
	local offset = y * (width * 3 + 1) + 1 + x * 3
	return string.byte(bytes, offset + 1, offset + 3)
end

return function(t)
	t.test("crc32 matches the PNG spec's IEND chunk", function()
		t.expect(Png.crc32("IEND") == 0xAE426082)
	end)

	t.test("encodes header and pixels", function()
		local png = Png.encode(4, 3, function(x, y)
			return x * 10, y * 20, 7
		end)
		t.expect(string.sub(png, 1, 8) == "\x89PNG\r\n\x1a\n" and string.sub(png, 13, 16) == "IHDR")
		local w, h, depth, colour = string.unpack(">I4I4BB", png, 17)
		t.expect(w == 4 and h == 3 and depth == 8 and colour == 2)
		local r, g, b = pixelAt(png, 4, 3, 2)
		t.expect(r == 30 and g == 40 and b == 7, `got {r},{g},{b}`)
		t.expect(string.sub(png, -8, -5) == "IEND")
	end)

	t.test("theme art spans several stored blocks and uses the theme colours", function()
		local png = Png.themeArt(200, 120, "#845ef7", "#ffa94d")
		t.expect(#png > 65535, "more than one deflate block")
		local r, g, b = pixelAt(png, 200, 100, 60)
		t.expect(r == 255 and g == 255 and b == 255, "white disc in the centre")
		r, g, b = pixelAt(png, 200, 0, 0)
		t.expect(r == 0x84 and g == 0x5e and b == 0xf7, "primary at the top")
	end)
end
