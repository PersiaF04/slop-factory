local RateLimit = require("../packages/framework/src/RateLimit")
local Validate = require("../packages/framework/src/Validate")

return function(t)
	t.test("rejects malformed remote args", function()
		local checks =
			{ Validate.integer(1, 10), Validate.oneOf({ "buy", "sell" }), Validate.string(8) }
		t.expect(Validate.args(checks, 3, "buy", "ok"))
		t.expect(not Validate.args(checks, 3, "buy"), "missing arg")
		t.expect(not Validate.args(checks, 3, "buy", "ok", true), "extra arg")
		t.expect(not Validate.args(checks, 3.5, "buy", "ok"), "fraction")
		t.expect(not Validate.args(checks, 0 / 0, "buy", "ok"), "NaN")
		t.expect(not Validate.args(checks, math.huge, "buy", "ok"), "inf")
		t.expect(not Validate.args(checks, "3", "buy", "ok"), "string number")
		t.expect(not Validate.args(checks, 3, "steal", "ok"), "unknown option")
		t.expect(not Validate.args(checks, 3, "buy", "toolongstring"), "long string")
		t.expect(not Validate.args(checks, 3, "buy", "\255"), "invalid utf8")
		t.expect(not Validate.args({ Validate.number(0, 1) }, nil), "nil")
		t.expect(Validate.args({ Validate.boolean() }, false))
	end)

	t.test("rate limit allows a burst then refills", function()
		local time = 0
		local limiter = RateLimit.new(2, 1, function()
			return time
		end)
		t.expect(limiter:allow("a") and limiter:allow("a"))
		t.expect(not limiter:allow("a"), "burst exhausted")
		t.expect(limiter:allow("b"), "keys are independent")
		time = 1
		t.expect(limiter:allow("a"), "refilled one token")
		t.expect(not limiter:allow("a"))
		time = 100
		t.expect(limiter:allow("a") and limiter:allow("a") and not limiter:allow("a"), "capped")
		limiter:forget("a")
		t.expect(limiter:allow("a"), "fresh after forget")
	end)

	t.test("list checks a short array of valid values", function()
		local check = Validate.list(Validate.string(16), 3)
		t.expect(check({}) and check({ "i1", "i2", "i3" }))
		t.expect(not check({ "i1", "i2", "i3", "i4" }) and not check("i1") and not check({ 1 }))
		local mixed: { [any]: string } = { "i1" }
		mixed.x = "i2"
		t.expect(not check(mixed) and not check({ string.rep("i", 17) }))
	end)
end
