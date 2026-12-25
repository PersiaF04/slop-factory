local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Distinct = require("../tools/factory/distinct")
local Ideas = require("../tools/factory/ideas")
local Spec = require("../tools/factory/spec")

local TRENDS_PATH, REPORT_PATH =
	"tests/fixtures/ideas/trends.yaml", "tests/fixtures/ideas/report.json"
local TRENDS = serde.decode("yaml", fs.readFile(TRENDS_PATH))
local REPORT = serde.decode("json", fs.readFile(REPORT_PATH))

local function games(): { [string]: any }
	local all = {}
	for _, slug in fs.readDir("games") do
		if fs.isFile(`games/{slug}/spec.yaml`) then
			all[slug] = serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
		end
	end
	return all
end

return function(t)
	t.test("fixtures draft the same specs, in rank order, every time", function()
		local drafts = Ideas.run(TRENDS, REPORT, games())
		local again = Ideas.run(TRENDS, REPORT, games())
		local slugs = {}
		for index, draft in drafts do
			table.insert(slugs, `{draft.template}:{draft.slug}`)
			t.expect(serde.encode("yaml", draft) == serde.encode("yaml", again[index]))
		end
		local got = table.concat(slugs, " ")
		t.expect(got == "tame:filume-nono grow:zeno-pitame tycoon:tapi-kasuro", got)
	end)

	t.test("every draft passes the spec schema and the distinctness gate", function()
		local all = games()
		for _, draft in Ideas.run(TRENDS, REPORT, games()) do
			local parsed, errors = Spec.parse(serde.encode("yaml", draft), draft.template)
			t.expect(parsed, `{draft.slug}: {table.concat(errors, "; ")}`)
			all[draft.slug] = draft
		end
		local errors = Distinct.check(all)
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)

	t.test("a hook whose draft is too close to its base is skipped with a note", function()
		local trends = table.clone(TRENDS)
		trends.hooks =
			{ { template = "obby", mechanic = "Every lantern you pass dims the last one" } }
		local drafts, notes = Ideas.run(trends, nil, games())
		t.expect(#drafts == 0 and string.find(notes[1], "% like lantern%-climb$"), notes[1])
	end)

	t.test("main writes each draft with a review header", function()
		local folder = "build/test-drafts"
		local notes = Ideas.main(TRENDS_PATH, REPORT_PATH, folder)
		local text = fs.readFile(`{folder}/filume-nono/spec.yaml`)
		fs.removeDir(folder)
		t.expect(#notes == 3 and string.find(text, "^# Draft by factory ideas"), notes[1])
	end)
end
