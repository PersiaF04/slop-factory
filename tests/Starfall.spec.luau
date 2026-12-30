-- Starfall Catch (#1756 S1): seeded patterns inside the bowl, chain maths, golden stars only
-- on a glide, shards stun, and star thresholds a strong round reaches.
local Starfall = require("../templates/simulator/src/shared/Starfall")

return function(t)
	t.test("a round is seeded, stays in the bowl and mixes the three kinds", function()
		local a, b = Starfall.round(42), Starfall.round(42)
		t.expect(#a == #b and a[5].x == b[5].x and a[#a].at == b[#b].at, "same seed, same round")
		t.expect(Starfall.round(43)[5].x ~= a[5].x, "another seed, another round")
		local kinds = {}
		for _, d in a do
			t.expect(math.sqrt(d.x ^ 2 + d.z ^ 2) <= Starfall.RADIUS, "inside the bowl")
			t.expect(d.at >= 0 and d.at < Starfall.ROUND - Starfall.FALL, "lands before the end")
			kinds[d.kind] = (kinds[d.kind] or 0) + 1
		end
		t.expect(
			#a >= 60 * Starfall.SCALE ^ 2
				and kinds.star > kinds.gold
				and kinds.gold > 0
				and kinds.shard > 0,
			`{#a} drops`
		)
	end)

	t.test("a harder Sky Atlas level drops more stars and more shards (#1756 E3)", function()
		local function mix(d: number?): (number, number) -- drops and shards over 20 rounds
			local all, shards = 0, 0
			for seed = 1, 20 do
				for _, drop in Starfall.round(seed, d) do
					all, shards = all + 1, shards + (if drop.kind == "shard" then 1 else 0)
				end
			end
			return all, shards
		end
		local all, shards = mix(nil)
		local hardAll, hardShards = mix(8)
		t.expect(hardAll > all and hardShards / hardAll > shards / all, "busier and riskier")
		t.expect(Starfall.round(5, 0)[3].x == Starfall.round(5)[3].x, "no level: today's round")
	end)

	t.test("the guided round is seeded, slow and reachable from the spawn lane", function()
		local drops, again = Starfall.guided(42), Starfall.guided(42)
		t.expect(#drops == Starfall.GUIDED.count and drops[1].x == again[1].x, "seeded")
		local first = drops[1]
		t.expect(
			math.sqrt(first.x ^ 2 + (first.z - Starfall.ENTRY_Z) ^ 2) <= 20,
			"the first star opens within reach of spawn"
		)
		for i, d in drops do
			t.expect(d.kind == "star" and d.at == i * Starfall.GUIDED.every, "slow ordinary stars")
			if i > 1 then
				local before = drops[i - 1]
				t.expect(
					math.sqrt((d.x - before.x) ^ 2 + (d.z - before.z) ^ 2) <= 16,
					`drop {i} is a short step from the last`
				)
				t.expect(d.z > before.z, "the lane leads into the bowl")
			end
		end
		local last = drops[#drops]
		t.expect(math.sqrt(last.x ^ 2 + last.z ^ 2) <= 24, "the lane ends near the middle")
		t.expect(last.at + Starfall.FALL < Starfall.GUIDED.round, "lands inside the round")
	end)

	t.test("chains multiply, gold needs a glide, shards stun and break the chain", function()
		local c = { chain = 0, score = 0, caught = 0 }
		local pts
		for i = 1, 10 do
			c, pts = Starfall.catch(c, "star", i, 0)
		end
		t.expect(c.chain == 10 and Starfall.mult(10) == 2 and pts == 2, "two steps up by ten")
		local held = c.score
		c, pts = Starfall.catch(c, "gold", 11, 2)
		t.expect(pts == 0 and c.score == held, "a grounded catch misses gold")
		c, pts = Starfall.catch(c, "gold", 12, 8)
		t.expect(pts == 10 and c.chain == 11, "gold on a glide: 5 x 2")
		c = Starfall.catch(c, "shard", 13, 0)
		t.expect(c.chain == 0 and c.stunned == 13 + Starfall.STUN, "the shard stuns")
		local _, none = Starfall.catch(c, "star", 13.5, 0)
		t.expect(none == 0, "stunned catches nothing")
		c = Starfall.catch(c, "star", 20, 0)
		c = Starfall.catch(c, "star", 20 + Starfall.CHAIN_WINDOW + 0.1, 0)
		t.expect(c.chain == 1, "a slow catch restarts the chain")
		t.expect(Starfall.mult(1000) == Starfall.MULT_CAP, "the multiplier caps")
	end)

	t.test("three stars take a near-perfect round, one star a decent one, on any seed", function()
		-- The bowl is SCALE^2 the area at the same drop density, so a runner reaches about one
		-- drop in SCALE^2 (the nearest of that many is as near as the old bowl's one): every
		-- SCALE^2-th drop is the old round's pace, and the thresholds hold on that share.
		local area = Starfall.SCALE ^ 2
		local function play(seed: number, share: number, glide: boolean): number
			local c, n = { chain = 0, score = 0, caught = 0 }, 0
			for _, d in Starfall.round(seed) do
				n += 1
				if d.kind ~= "shard" and n % area == 0 and (n // area % 100) < share * 100 then
					c = Starfall.catch(c, d.kind, d.at, if glide then 9 else 0)
				end
			end
			return c.score
		end
		for _, seed in { 1, 7, 42, 99, 1234 } do
			local perfect, decent = play(seed, 1, true), play(seed, 0.6, false)
			t.expect(perfect >= Starfall.STARS[3], `seed {seed}: perfect {perfect}`)
			t.expect(
				decent >= Starfall.STARS[1] and decent < Starfall.STARS[3],
				`seed {seed}: decent {decent}`
			)
		end
	end)
end
