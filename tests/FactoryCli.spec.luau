local Cli = require("../tools/factory/cli")

return function(t)
	t.test("accepts new and validate with a yaml spec", function()
		local cmd = Cli.parse({ "new", "games/demo/spec.yaml" })
		t.expect(cmd ~= nil and cmd.name == "new" and cmd.spec == "games/demo/spec.yaml")
		t.expect(Cli.parse({ "validate", "spec.yml" }) ~= nil)
	end)

	t.test("rejects unknown commands and missing specs", function()
		local cmd, err = Cli.parse({ "deploy", "spec.yaml" })
		t.expect(cmd == nil and err == Cli.USAGE)
		t.expect(Cli.parse({ "new" }) == nil)
		t.expect(Cli.parse({ "new", "spec.json" }) == nil)
	end)
end
