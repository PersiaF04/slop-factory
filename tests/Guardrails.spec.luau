-- Guardrails for a young audience (engagement rule 15, growth rec 10; docs/research/actions.md
-- A12, A46): no countdown sits beside a purchase prompt (timers are for events, never for
-- buying), and ranks are cosmetic: every schema's `ranks` items and every golden spec's ranks
-- carry only display fields, so a rank can never hold a stat or multiplier reward.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local PROMPT = "Prompt%a*Purchase"
local COUNTDOWN = { "[Cc]ountdown", "secondsLeft", "timeLeft", "endsAt" }
local NEAR = 15 -- lines either side of a prompt
local COSMETIC = { id = true, name = true, total = true, title = true, color = true }

local function luauFiles(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			luauFiles(path, out)
		elseif string.match(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

-- Line numbers of countdown references within NEAR lines of a purchase prompt.
local function countdownNearPrompt(source: string): { number }
	local lines = string.split(source, "\n")
	local hits = {}
	for i, line in lines do
		if string.find(line, PROMPT) then
			for j = math.max(1, i - NEAR), math.min(#lines, i + NEAR) do
				for _, pattern in COUNTDOWN do
					if string.find(lines[j], pattern) and not table.find(hits, j) then
						table.insert(hits, j)
					end
				end
			end
		end
	end
	return hits
end

return function(t)
	t.test("the countdown lint flags a timer beside a purchase prompt", function()
		local bad =
			"label.Text = SessionHooks.countdown(endsAt, now)\nM:PromptProductPurchase(p, 1)"
		t.expect(#countdownNearPrompt(bad) == 1)
		local far = "x.Text = countdown()\n"
			.. string.rep("\n", NEAR + 1)
			.. "M:PromptGamePassPurchase()"
		t.expect(#countdownNearPrompt(far) == 0, "an event banner elsewhere in the file is fine")
	end)

	t.test("no template or framework file shows a countdown beside a purchase prompt", function()
		local files = luauFiles("templates", {})
		luauFiles("packages/framework/src", files)
		for _, path in files do
			local hits = countdownNearPrompt(fs.readFile(path))
			t.expect(#hits == 0, `{path}:{hits[1]}: countdown beside a purchase prompt`)
		end
	end)

	t.test("ranks are cosmetic in every schema and golden spec", function()
		local seen = 0
		for _, name in fs.readDir("tools/factory/schemas") do
			local schema = serde.decode("json", fs.readFile(`tools/factory/schemas/{name}`))
			local ranks = schema.properties and schema.properties.ranks
			if ranks then
				seen += 1
				t.expect(ranks.items.additionalProperties == false, `{name}: ranks must be closed`)
				for field in ranks.items.properties do
					t.expect(COSMETIC[field], `{name}: rank field {field} is not cosmetic`)
				end
			end
		end
		for _, slug in fs.readDir("games") do
			local path = `games/{slug}/spec.yaml`
			local spec = fs.isFile(path) and serde.decode("yaml", fs.readFile(path))
			for _, rank in spec and spec.ranks or {} do
				for field in rank do
					t.expect(COSMETIC[field], `{slug}: rank field {field} is not cosmetic`)
				end
			end
		end
		t.expect(seen >= 1, "the fighter schema declares ranks")
	end)
end
