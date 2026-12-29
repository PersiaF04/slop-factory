-- The endless sky (#1756): generated zones past Kite Rush's spec are deterministic, named
-- uniquely, and priced on a rising curve that stays finite to ZoneGen.MAX.
local Config = require("../games/kite-rush/Config")
local ZoneGen = require("../templates/simulator/src/shared/ZoneGen")

local function finite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge
end

local function all(): { any }
	local out = {}
	for n = #Config.zones + 1, ZoneGen.MAX do
		out[n] = ZoneGen.zone(Config, n)
	end
	return out
end

return function(t)
	local zones = all()
	local first, last = #Config.zones + 1, ZoneGen.MAX

	t.test("zonegen: the same n is the same zone; ids round-trip", function()
		t.expect(ZoneGen.zone(Config, first - 1) == nil and ZoneGen.zone(Config, 20.5) == nil)
		local copy = table.clone(Config)
		for _, n in { first, 77, 4321, last } do
			local a, b = zones[n], ZoneGen.zone(copy, n) :: any
			t.expect(a.name == b.name and a.cost == b.cost and a.tint == b.tint, `{n}`)
			t.expect(ZoneGen.number(Config, a.id) == n, `{a.id} round-trips`)
		end
		t.expect(ZoneGen.number(Config, "cliffs") == 2 and ZoneGen.number(Config, "z3") == nil)
		t.expect(ZoneGen.number(Config, `z{last + 1}`) == nil, "past MAX is no zone")
		t.expect(ZoneGen.zone(Config, last * 3) ~= nil, "the generator itself never stops")
	end)

	t.test("zonegen: prices rise every zone, stay finite, and the gates never fall", function()
		local before = Config.zones[#Config.zones]
		for n = first, last do
			local z = zones[n]
			t.expect(z.cost > before.cost and z.cost <= ZoneGen.CAP, `zone {n} costs {z.cost}`)
			t.expect(z.bonus >= before.bonus and finite(z.bonus), `zone {n} bonus {z.bonus}`)
			t.expect(z.rebirths >= (before.rebirths or 0) and finite(z.rebirths), `{n} rebirths`)
			before = z
		end
	end)

	t.test("zonegen: names are unique, landmarks every episode, biomes remixed", function()
		local seen = {}
		for n = first, 2000 do
			local z = zones[n]
			t.expect(not seen[z.name], `{z.name} is used twice`)
			seen[z.name] = true
			t.expect(z.landmark == (n % ZoneGen.EPISODE == 0), `zone {n} landmark`)
			t.expect(z.biome ~= z.tint and z.biome ~= "meadow", `zone {n} remixes`)
		end
		t.expect(ZoneGen.roman(18) == "XVIII" and ZoneGen.roman(4) == "IV")
	end)
end
