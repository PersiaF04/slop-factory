-- Genre benchmark gate (#295 part 4): every benchmark file names a template, is well formed
-- and is covered by that template's code, apart from gaps owned by a #295 lift part.
local fs = require("@lune/fs")
local Benchmarks = require("./Benchmarks")

-- Lift part per template in #295; a gap must name its template's part.
local LIFT = {
	simulator = 6,
	tycoon = 7,
	obby = 8,
	collector = 9,
	grow = 10,
	raise = 11,
	tame = 12,
	rng = 13,
	defense = 14,
	rpg = 15,
	fighter = 16,
}

local function genres(): { string }
	local list = {}
	for _, name in fs.readDir(Benchmarks.DIR) do
		table.insert(list, (string.gsub(name, "%.yaml$", "")))
	end
	table.sort(list)
	return list
end

return function(t)
	t.test("every benchmark is a template's, with six or more unique mechanics", function()
		for _, genre in genres() do
			local bench = Benchmarks.load(genre)
			t.expect(bench.genre == genre, `{genre}.yaml: genre is {bench.genre}`)
			t.expect(fs.isDir(`templates/{genre}/src`), `{genre}.yaml: no templates/{genre}`)
			t.expect(#bench.mechanics >= 6, `{genre}.yaml: under six mechanics`)
			local seen = {}
			for _, m in bench.mechanics do
				t.expect(type(m.id) == "string" and not seen[m.id], `{genre}: bad id {m.id}`)
				seen[m.id] = true
				t.expect((m.uses == nil) ~= (m.gap == nil), `{genre}.{m.id}: uses or gap`)
				t.expect(m.gap == nil or m.gap == LIFT[genre], `{genre}.{m.id}: gap part`)
			end
		end
	end)

	t.test("every template has a benchmark and a uniqueMechanic", function()
		for _, template in fs.readDir("templates") do
			t.expect(fs.isFile(`{Benchmarks.DIR}/{template}.yaml`), `no benchmark for {template}`)
			local config = fs.readFile(`templates/{template}/src/shared/Config.luau`)
			t.expect(string.find(config, 'uniqueMechanic = "%a'), `{template}: no uniqueMechanic`)
		end
	end)

	t.test("each template covers its benchmark", function()
		for _, genre in genres() do
			local missing = Benchmarks.coverage(genre).missing
			t.expect(#missing == 0, `{genre} lacks {table.concat(missing, ", ")}`)
		end
	end)

	t.test("coverage splits covered mechanics from gaps", function()
		-- A fixture, so closing a live gap never breaks this test.
		local dir = Benchmarks.DIR
		Benchmarks.DIR = "tests/fixtures/benchmarks"
		local ok, cover = pcall(Benchmarks.coverage, "obby")
		Benchmarks.DIR = dir
		t.expect(ok, cover)
		t.expect(
			table.find(cover.covered, "checkpoints") and table.find(cover.gaps, "future-mechanic")
		)
	end)
end
