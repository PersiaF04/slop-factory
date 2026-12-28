--!strict
-- A deterministic 0..1 stream for a seed, shared by every seeded minigame (Starfall, Ring Rush)
-- so the server, the client and specs agree on a round from its seed alone. An LCG with the
-- seed hashed first (nearby seeds would otherwise give near-identical rounds) and its first
-- two draws skipped (they track the seed closely).
return function(seed: number): () -> number
	local s = (math.floor(seed) * 2654435761) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	local function nxt(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
	nxt()
	nxt()
	return nxt
end
