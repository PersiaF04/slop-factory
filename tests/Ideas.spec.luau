local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Approve = require("../tools/factory/ideas/approve")
local Cli = require("../tools/factory/cli")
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
		t.expect(got == "tame:dono-rolufi grow:nono-taze tycoon:dodolu-dono", got)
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
		local text = fs.readFile(`{folder}/dono-rolufi/spec.yaml`)
		fs.removeDir(folder)
		t.expect(#notes == 3 and string.find(text, "^# Draft by factory ideas"), notes[1])
	end)

	-- The fixture drafts come from the fixture trends, as `factory ideas` writes them. Their
	-- invented slugs follow today's games, so read them from what it wrote, not a fixed name.
	local function written(notes: { string }): { string }
		local slugs = {}
		for _, note in notes do
			table.insert(slugs, string.match(note, "^wrote .*/([%w%-]+)/spec%.yaml$"))
		end
		return slugs
	end

	t.test("approve re-checks a draft against today's games and names the gate", function()
		local folder = "build/test-approve"
		local slug = written(Ideas.main(TRENDS_PATH, REPORT_PATH, folder))[1]
		local text = fs.readFile(`{folder}/{slug}/spec.yaml`)
		fs.removeDir(folder)
		local spec, errors = Approve.check(text, games())
		t.expect(spec and spec.slug == slug, table.concat(errors, "\n"))
		local now = games()
		now[slug] = spec
		t.expect(select(2, Approve.check(text, now))[1] == `slug: games/{slug} already exists`)
		now = { twin = spec }
		t.expect(string.find(select(2, Approve.check(text, now))[1], "% like twin; make it"))
		local copied = string.gsub(text, "\nname: [^\n]+", "\nname: Super Saiyan Farm", 1)
		t.expect(string.find(select(2, Approve.check(copied, {}))[1], "(IP guard)", 1, true))
		t.expect(Cli.parse({ "approve", slug }).spec == slug)
		t.expect(Cli.parse({ "approve" }) == nil and Cli.parse({ "approve", "A b" }) == nil)
	end)

	t.test(
		"approve moves a passing draft into games and generates it; a refusal keeps it",
		function()
			local drafts, gamesDir = "build/test-approve-drafts", "build/test-approve-games"
			local slugs = written(Ideas.main(TRENDS_PATH, REPORT_PATH, drafts))
			local slug, other = slugs[1], slugs[2]
			fs.writeDir(gamesDir)
			local notes, ok = Approve.main(slug, drafts, gamesDir)
			local moved = fs.isFile(`{gamesDir}/{slug}/Config.luau`)
			local gone = not fs.isDir(`{drafts}/{slug}`)
			local header = string.find(fs.readFile(`{gamesDir}/{slug}/spec.yaml`), "Draft by")
			-- The other draft clashes with nothing, but a copy of the approved one under it would.
			fs.writeFile(`{drafts}/{other}/spec.yaml`, fs.readFile(`{gamesDir}/{slug}/spec.yaml`))
			local refused, again = Approve.main(other, drafts, gamesDir)
			local kept = fs.isFile(`{drafts}/{other}/spec.yaml`)
			fs.removeDir(drafts)
			fs.removeDir(gamesDir)
			t.expect(ok and moved and gone and not header, table.concat(notes, "\n"))
			t.expect(not again and kept and string.find(refused[1], "stays a draft"), refused[2])
			t.expect(not select(2, Approve.main("nope", drafts, gamesDir)))
		end
	)
end
