local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Maturity = require("../tools/publish/maturity")

return function(t)
	t.test("each tier records its label and answers for the owner", function()
		local label, lines = Maturity.answers({ slug = "a" })
		t.expect(label == "Mild" and lines[1] == "Violence: at most mild")
		t.expect(table.find(lines, "Strong language: no") and table.find(lines, "Voice chat: no"))
		label = Maturity.answers({ slug = "b", audience = "teen" })
		t.expect(label == "Moderate")
		label, lines = Maturity.answers({ slug = "c", audience = "mature" })
		t.expect(label == "Restricted" and table.find(lines, "Romantic themes: yes"))
		t.expect(not pcall(Maturity.answers, { slug = "d", audience = "adults" }))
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
