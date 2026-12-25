-- IP guard: no spec in games/ may use a well-known anime's names or techniques (docs/decisions.md).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local IpGuard = require("../tools/factory/ipguard")

local blocklist = IpGuard.parse(fs.readFile("tools/factory/ip-blocklist.txt"))

return function(t)
	t.test("every game in games/ passes the IP guard", function()
		for _, slug in fs.readDir("games") do
			local spec = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
			local errors = IpGuard.check(spec, blocklist)
			t.expect(#errors == 0, `{slug}: {table.concat(errors, "\n")}`)
		end
	end)

	t.test("the blocklist parses one entry per comma, skipping comments", function()
		t.expect(
			#blocklist > 100 and table.find(blocklist, "yugioh") and not table.find(blocklist, "")
		)
	end)

	t.test("exact, spaced, cased and misspelt names fail and name the field", function()
		local spec = {
			units = { { name = "Captain Rasengan" } },
			moves = { "Kame Hamehaa" },
			voiceLines = { "Believe in the SUPER-SAIYAN inside you!" },
		}
		local errors = IpGuard.check(spec, blocklist)
		t.expect(#errors == 3, table.concat(errors, "\n"))
		t.expect(
			string.find(errors[1], 'moves.1: "Kame Hamehaa" is too close to "kamehameha"', 1, true),
			errors[1]
		)
	end)

	t.test("original names and everyday words pass", function()
		local spec = {
			name = "Glow Dojo",
			units = { { name = "Ember Fox" }, { name = "Gokart Gary" } },
			moves = { "Lantern Slam", "Breeze Step", "Pasta Toss" },
			caption = "Train your aura, rank up from E to S, and transform at level 50!",
		}
		local errors = IpGuard.check(spec, blocklist)
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)

	t.test("publish ids and asset ids are not scanned", function()
		t.expect(
			#IpGuard.check({ publish = { note = "Goku" }, assets = { "Luffy" } }, blocklist) == 0
		)
	end)
end
