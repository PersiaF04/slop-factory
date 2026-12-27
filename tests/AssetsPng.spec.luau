local Png = require("../tools/factory/assets/png")

-- The raw scanlines of our own stored-block PNG (no compression to undo).
local function scanlines(png: string): string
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
	return table.concat(raw)
end

-- Reads an RGB pixel back out.
local function pixelAt(png, width, x, y)
	local offset = y * (width * 3 + 1) + 1 + x * 3
	return string.byte(scanlines(png), offset + 1, offset + 3)
end

-- The red and alpha bytes of an RGBA pixel.
local function rgbaAt(png: string, width: number, x: number, y: number): (number, number)
	local bytes, offset = scanlines(png), y * (width * 4 + 1) + 1 + x * 4
	return string.byte(bytes, offset + 1), string.byte(bytes, offset + 4)
end

return function(t)
	t.test("crc32 matches the PNG spec's IEND chunk", function()
		t.expect(Png.crc32("IEND") == 0xAE426082)
	end)

	t.test("encodes header and pixels", function()
		local png = Png.encode(4, 3, function(x, y)
			return x * 10, y * 20, 7
		end)
		t.expect(string.sub(png, 1, 8) == "\137PNG\r\n\26\n" and string.sub(png, 13, 16) == "IHDR")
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

	t.test("tornPaper writes RGBA with a transparent torn silhouette and an ink edge", function()
		local W = 256 -- the real plan size; TORN is proportioned for it
		local png = Png.tornPaper(W, W, "#fff3d6", "#c99a62", "#1e223c")
		local _, _, _, colour = string.unpack(">I4I4BB", png, 17)
		t.expect(colour == 6, "RGBA (colour type 6)")
		local function rgba(x: number, y: number): (number, number)
			return rgbaAt(png, W, x, y)
		end
		local _, corner = rgba(0, 0)
		local r, centre = rgba(128, 128)
		t.expect(corner == 0, "the corner is outside the torn sheet")
		t.expect(r >= 0xf0 and centre == 255, `paper fill at centre ({r})`)
		-- The silhouette sits inside TORN + max jag (17): the topmost opaque pixel of the
		-- centre column is under 41 px, so the 9-slice border never stretches torn art.
		local topmost = W
		for y = 0, W - 1 do
			local _, a = rgba(128, y)
			if a > 0 then
				topmost = y
				break
			end
		end
		t.expect(topmost < Png.TORN + 17, `torn band ends by the slice border ({topmost})`)
	end)

	t.test("paperCloud is a torn puff on a transparent sky, inked at its edge", function()
		local W, H = 512, 256 -- the plan size
		local png = Png.paperCloud(W, H, "#fff3d6", "#c99a62", "#1e223c")
		local _, _, _, colour = string.unpack(">I4I4BB", png, 17)
		t.expect(colour == 6, "RGBA (colour type 6)")
		local _, corner = rgbaAt(png, W, 4, 4)
		local _, under = rgbaAt(png, W, 266, H - 6)
		local r, centre = rgbaAt(png, W, 266, 150)
		t.expect(corner == 0 and under == 0, "sky in the corner and under the torn base")
		t.expect(r >= 0xf0 and centre == 255, `paper inside the puff ({r})`)
		local edge -- walking down the middle, the first opaque pixel is the ink tear
		for y = 0, H - 1 do
			local red, a = rgbaAt(png, W, 266, y)
			if a > 0 then
				edge = red
				break
			end
		end
		t.expect(edge == 0x1e, `the inked tear first ({edge})`)
	end)

	t.test("kiteArt draws a patchwork paper kite with an inked edge on the theme's sky", function()
		local base = { paper = "#fff3d6", kraft = "#c99a62", ink = "#1e223c" }
		local W = 128
		local png = Png.kiteArt(W, W, "#4dabf7", "#ffd43b", base)
		t.expect(select(1, pixelAt(png, W, 0, 0)) == 0x4d, "the sky's primary at the top")
		local r, g = pixelAt(png, W, 52, 38)
		t.expect(r == 0xff and g == 0xd4, "kite colour in the upper-left patch")
		t.expect(select(3, pixelAt(png, W, 76, 38)) == 0xd6, "paper in the upper-right patch")
		t.expect(select(1, pixelAt(png, W, 64, 46)) == 0xc9, "a kraft spar through the middle")
		local edge -- walking down the middle, the first non-sky pixel is the inked edge
		for y = 0, W - 1 do
			local red = pixelAt(png, W, 64, y)
			if red < 0x4d then
				edge = red
				break
			end
		end
		t.expect(edge == 0x1e, `the inked edge first ({edge})`)
	end)
end
