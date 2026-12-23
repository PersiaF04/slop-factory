local Version = require("../packages/framework/src/Version")

return function(t)
	t.test("parses x.y.z", function()
		local v = Version.parse("1.20.3")
		t.expect(v ~= nil and v.major == 1 and v.minor == 20 and v.patch == 3)
	end)

	t.test("rejects malformed versions", function()
		t.expect(Version.parse("1.2") == nil)
		t.expect(Version.parse("v1.2.3") == nil)
		t.expect(Version.parse("1.2.3-beta") == nil)
	end)

	t.test("compares numerically, not lexically", function()
		local p = Version.parse
		t.expect(Version.compare(p("1.10.0") :: any, p("1.9.0") :: any) == 1)
		t.expect(Version.compare(p("0.1.0") :: any, p("0.1.0") :: any) == 0)
		t.expect(Version.compare(p("0.1.9") :: any, p("2.0.0") :: any) == -1)
	end)

	t.test("framework version is valid", function()
		t.expect(Version.parse(Version.FRAMEWORK) ~= nil)
	end)
end
