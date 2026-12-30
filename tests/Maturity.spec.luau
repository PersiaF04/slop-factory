local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Maturity = require("../tools/publish/maturity")

return function(t)
	t.test("each tier records its label and answers for the owner", function()
		local label, lines = Maturity.answers({ slug = "a" })
		t.expect(label == "Mild" and string.find(lines[1], "the tier allows at most mild", 1, true))
		t.expect(table.find(lines, "Strong language: no") and table.find(lines, "Voice chat: no"))
		label = Maturity.answers({ slug = "b", audience = "teen" })
		t.expect(label == "Moderate")
		label, lines = Maturity.answers({ slug = "c", audience = "mature" })
		t.expect(label == "Restricted" and table.find(lines, "Romantic themes: yes"))
		t.expect(not pcall(Maturity.answers, { slug = "d", audience = "adults" }))
	end)

	t.test("answers the spec decides say where they came from", function()
		local function answers(slug)
			local _, lines =
				Maturity.answers(serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`)))
			return table.concat(lines, "\n")
		end
		local kite = answers("kite-rush")
		-- Kite Rush's Breeze Egg costs Breeze, which no product sells — but Static (the
		-- event egg's currency) and extra spins do, so two roll sources are paid items.
		t.expect(
			string.find(kite, "Paid random items: yes (Heroic Critter Egg, Daily Spin", 1, true),
			kite
		)
		local summon = answers("mossgate-defence")
		t.expect(string.find(summon, "Paid random items: yes (Summon cost Robux", 1, true), summon)
		t.expect(string.find(kite, "Violence: none (no combat in simulator", 1, true))
		t.expect(string.find(kite, "Paid item trading: no", 1, true))
		-- Wisp RNG's rolls are free, but its Robux Luck Potion changes their odds (#320).
		local wisp = answers("wisp-rng")
		t.expect(string.find(wisp, "Paid random items: yes (Wisp RNG cost", 1, true), wisp)
		local fighter = answers("kettle-spirit-academy")
		t.expect(string.find(fighter, "Violence: mild (fighter combat", 1, true), fighter)
		local _, traded = Maturity.answers({
			slug = "x",
			template = "collector",
			social = { paidTrading = true },
		})
		t.expect(table.find(traded, "Paid item trading: yes (social.paidTrading is on)"))
	end)

	t.test("the summary names the game and label and says it is never auto-submitted", function()
		local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		local text = Maturity.summary(spec)
		t.expect(
			string.find(
				text,
				`### {spec.name}: expect the **Mild** maturity label (all-ages)`,
				1,
				true
			)
		)
		t.expect(
			string.find(text, "never auto-submitted", 1, true)
				and string.find(text, "\n- Crude humour")
		)
	end)

	t.test("publishing prints the summary and never calls a questionnaire API", function()
		local source = fs.readFile("tools/publish/init.luau")
			.. fs.readFile("tools/publish/maturity.luau")
		t.expect(string.find(source, "Maturity.summary(spec)", 1, true))
		t.expect(not string.find(string.lower(source), "questionnaire/"), "no submission endpoint")
	end)
end
