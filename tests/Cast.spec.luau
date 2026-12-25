local fs = require("@lune/fs")
local Cast = require("../tools/factory/cast")
local IpGuard = require("../tools/factory/ipguard")

local blocklist = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt"))

return function(t)
	t.test("one original character per archetype with three distinct moves", function()
		local cast = Cast.generate(42, blocklist)
		t.expect(#cast == #Cast.ARCHETYPES)
		local names = {}
		for i, character in cast do
			t.expect(character.archetype == Cast.ARCHETYPES[i] and not names[character.name])
			names[character.name] = true
			t.expect(#character.moves == 3 and character.moves[1] ~= character.moves[2])
			t.expect(string.find(character.backstory, character.name, 1, true) ~= nil)
		end
	end)

	t.test("a seed always gives the same cast and seeds differ", function()
		local a, b = Cast.generate(7, blocklist), Cast.generate(7, blocklist)
		t.expect(a[1].name == b[1].name and a[5].backstory == b[5].backstory)
		local differs = false
		for seed = 1, 20 do
			differs = differs or Cast.generate(seed, blocklist)[1].name ~= a[1].name
		end
		t.expect(differs, "different seeds should give different casts")
	end)

	t.test("property: no cast from 300 seeds trips the IP guard", function()
		for seed = 1, 300 do
			for _, character in Cast.generate(seed, blocklist) do
				t.expect(#IpGuard.check(character, blocklist) == 0, character.name)
			end
		end
	end)

	t.test("rerolls a character that hits the blocklist", function()
		local first = Cast.generate(42, blocklist)[1]
		local strict = table.clone(blocklist)
		table.insert(strict, (string.gsub(string.lower(first.name), " ", "")))
		local rerolled = Cast.generate(42, strict)[1]
		t.expect(rerolled.name ~= first.name and #IpGuard.check(rerolled, strict) == 0)
	end)
end
