-- Market trace (#294 part 4): a spec may record the market brief's as_of and the genre heat it
-- was drafted against; it stays out of Config.luau and shows on the dashboard by the verdict.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Generate = require("../tools/factory/generate")
local Render = require("../tools/dashboard/render")
local Spec = require("../tools/factory/spec")

local SAMPLE = fs.readFile("games/kite-rush/spec.yaml")

local function parse(trace: string): (any, string)
	local spec, errors = Spec.parse(SAMPLE .. `\nmarket: {trace}\n`, "simulator")
	return spec, table.concat(errors, "; ")
end

return function(t)
	t.test("a spec takes a market trace and checks it", function()
		local spec, errors = parse('{ as_of: "2026-12-25", heat: 4 }')
		t.expect(spec and spec.market.heat == 4, errors)
		t.expect(not parse('{ as_of: "2026-12-25", heat: 6 }'), "heat over 5")
		local _, missing = parse("{ heat: 3 }")
		t.expect(string.find(missing, "market", 1, true), missing)
	end)

	t.test("the trace stays out of Config.luau", function()
		local spec = assert(parse('{ as_of: "2026-12-25", heat: 4 }'))
		local config = Generate.files("simulator", spec, "games/kite-rush/spec.yaml")["Config.luau"]
		t.expect(not string.find(config, "as_of", 1, true), "market leaked into Config.luau")
	end)

	t.test("the dashboard shows the trace beside the verdict", function()
		local fixture = serde.decode("json", fs.readFile("tools/dashboard/fixtures/sample.json"))
		local slug = fixture.games[1].slug
		local verdicts = { games = { { slug = slug, verdict = "keep", arpdau = 1.5 } } }
		local html = Render.html(fixture, verdicts, { [slug] = { as_of = "2026-12-25", heat = 4 } })
		t.expect(
			string.find(
				html,
				"keep</span></dd><dt>ARPDAU</dt><dd>1.50</dd><dt>Market heat</dt>"
					.. "<dd>4/5 as of 2026-12-25</dd>",
				1,
				true
			),
			"trace after the verdict"
		)
		local _, count = string.gsub(Render.html(fixture, verdicts), "Market heat", "")
		t.expect(count == 0, "no trace row without a trace")
	end)
end
