--!strict
-- base64 decode (decode only): @lune/serde has none and ElevenLabs' with-timestamps
-- answer carries the mp3 as base64 (#982). Padding and whitespace are skipped.
local B64 = {}

local MAP = {}
for i = 1, 64 do
	MAP[string.sub("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i, i)] = i
		- 1
end

function B64.decode(text: string): string
	local bytes, acc, bits = {}, 0, 0
	for i = 1, #text do
		local v = MAP[string.sub(text, i, i)]
		if v then
			acc = acc * 64 + v
			bits += 6
			if bits >= 8 then
				bits -= 8
				bytes[#bytes + 1] = string.char(bit32.extract(acc, bits, 8))
				acc = if bits > 0 then bit32.extract(acc, 0, bits) else 0
			end
		end
	end
	return table.concat(bytes)
end

return B64
