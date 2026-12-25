local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Cli = require("../tools/factory/cli")
local Standout = require("../tools/factory/standout")

return function(t)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	local record = serde.decode("yaml", fs.readFile("tests/fixtures/retros/kite-rush.yaml"))

	t.test("a scale game gets a draft with its novelty and numbers", function()
		local scaled = table.clone(record)
		scaled.verdict = "scale"
		local text = assert(Standout.draft(spec, scaled))
		t.expect(string.find(text, "^# Standout Games nomination: Kite Rush"), text)
		t.expect(string.find(text, spec.uniqueMechanic, 1, true), "the novelty statement")
		t.expect(string.find(text, "D1 retention 21.0%, D7 6.0%", 1, true), text)
		t.expect(string.find(text, "submit it in Creator Hub", 1, true), "the owner submits")
	end)

	t.test("only a scale game with a record and a unique mechanic is nominated", function()
		local none, why = Standout.draft(spec, nil)
		t.expect(none == nil and string.find(why, "no results record", 1, true))
		local _, iterate = Standout.draft(spec, record)
		t.expect(string.find(iterate, "verdict is iterate", 1, true), iterate)
		local plain = table.clone(spec)
		plain.uniqueMechanic = nil
		local scaled = table.clone(record)
		scaled.verdict = "scale"
		t.expect(select(2, Standout.draft(plain, scaled)) ~= nil, "no novelty, no nomination")
	end)

	t.test("the CLI refuses a game without a scale record", function()
		t.expect(Cli.parse({ "standout", "kite-rush" }).spec == "kite-rush")
		t.expect(Cli.parse({ "standout" }) == nil and Cli.parse({ "standout", "A b" }) == nil)
		local run = process.spawn("lune", { "run", "tools/factory", "standout", "kite-rush" })
		t.expect(
			run.code == 1 and string.find(run.stdout, "no results record", 1, true),
			run.stdout
		)
	end)
end
