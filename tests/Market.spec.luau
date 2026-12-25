local Cli = require("../tools/factory/cli")
local Market = require("../tools/factory/market")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local FIXTURE = "tests/fixtures/market/market.yaml"

return function(t)
	local function errorsWith(change: (any) -> ()): { string }
		local brief = serde.decode("yaml", fs.readFile(FIXTURE))
		change(brief)
		return Market.check(brief)
	end

	t.test("the repo's brief is valid and rates every template", function()
		local brief, errors = Market.load()
		t.expect(brief ~= nil, table.concat(errors, "\n"))
		for _, template in fs.readDir("templates") do
			t.expect(Market.heat(brief, template) ~= nil, `brief does not rate {template}`)
		end
	end)

	t.test("the fixture loads and heat looks up by genre", function()
		local brief, errors = Market.load(FIXTURE)
		t.expect(brief ~= nil, table.concat(errors, "\n"))
		t.expect(Market.heat(brief, "grow") == 5 and Market.heat(brief, "horror") == 4)
		t.expect(Market.heat(brief, "tycoon") == nil)
	end)

	t.test("schema errors name the field", function()
		local hot = errorsWith(function(b)
			b.genres[1].heat = 6
		end)
		t.expect(hot[1] == "genres[1].heat: must be <= 5", hot[1])
		local date = errorsWith(function(b)
			b.as_of = "Dec 2026"
		end)
		t.expect(#date == 1 and string.find(date[1], "^as_of:"), date[1])
		local extra = errorsWith(function(b)
			b.games_to_copy = { "x" }
		end)
		t.expect(extra[1] == "games_to_copy: is not allowed", extra[1])
		local missing = errorsWith(function(b)
			b.saturated_loops = nil
		end)
		t.expect(missing[1] == "saturated_loops: is required", missing[1])
	end)

	t.test("cross-field checks: duplicates, future evidence, rising and saturated", function()
		local twice = errorsWith(function(b)
			b.genres[2].genre = "grow"
		end)
		t.expect(twice[1] == "genres[2].genre: grow is listed twice", twice[1])
		local future = errorsWith(function(b)
			b.genres[3].evidence_date = "2026-12-21"
		end)
		t.expect(future[1] == "genres[3].evidence_date: is after as_of 2026-12-20", future[1])
		local both = errorsWith(function(b)
			table.insert(b.saturated_loops, "Co-op Raids")
		end)
		t.expect(both[1] == "rising_mechanics[1]: co-op raids is also saturated", both[1])
	end)

	t.test("staleness warns after 45 days and fails at 90", function()
		local brief = { as_of = "2026-12-20" }
		local function status(today: string): (string, number, string)
			return Market.staleness(brief, today)
		end
		local ok, age, line = status("2027-02-03")
		t.expect(
			ok == "ok" and age == 45 and line == "market brief as_of 2026-12-20 is 45 days old"
		)
		local warn, warnAge, warnLine = status("2027-02-04")
		t.expect(warn == "warn" and warnAge == 46, `{warn} {warnAge}`)
		t.expect(
			string.find(warnLine, "^::warning file=docs/market/market.yaml::") ~= nil,
			warnLine
		)
		local almost = status("2027-03-19")
		t.expect(almost == "warn", almost)
		local fail, failAge, failLine = status("2027-03-20")
		t.expect(fail == "fail" and failAge == 90, `{fail} {failAge}`)
		t.expect(string.find(failLine, "^::error file=docs/market/market.yaml::") ~= nil, failLine)
		t.expect(status("2026-12-20") == "ok" and status("2028-01-01") == "fail")
	end)

	t.test("the factory CLI runs the gate on the repo's brief or a given one", function()
		local default = Cli.parse({ "market" })
		t.expect(default ~= nil and default.name == "market" and default.spec == Market.PATH)
		local given = Cli.parse({ "market", FIXTURE })
		t.expect(given ~= nil and given.spec == FIXTURE)
		t.expect(Cli.parse({ "market", "brief.json" }) == nil)
	end)
end
