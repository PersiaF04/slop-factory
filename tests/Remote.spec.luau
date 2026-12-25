local Movement = require("../packages/framework/src/Movement")
local RateLimit = require("../packages/framework/src/RateLimit")
local Remote = require("../packages/framework/src/Remote")
local Validate = require("../packages/framework/src/Validate")

local function v(x, y, z)
	return { X = x, Y = y, Z = z }
end

return function(t)
	t.test("range and speed checks", function()
		t.expect(Movement.distance(v(0, 0, 0), v(3, 4, 0)) == 5)
		t.expect(Movement.withinRange(v(0, 0, 0), v(3, 4, 0), 5))
		t.expect(not Movement.withinRange(v(0, 0, 0), v(3, 4, 0.1), 5))
		t.expect(Movement.plausible(v(0, 0, 0), v(16, 0, 0), 1, 16, 0))
		t.expect(not Movement.plausible(v(0, 0, 0), v(100, 0, 0), 1, 16, 4), "teleport")
		t.expect(not Movement.plausible(v(0, 0, 0), v(0, 0, 0), -1, 16, 4), "negative time")
	end)

	t.test("guarded remote drops bad and excess calls", function()
		local calls, rejects = {}, {}
		local time = 0
		local onEvent = Remote.guard({
			checks = { Validate.integer(1, 5) },
			limiter = RateLimit.new(2, 1, function()
				return time
			end),
			handler = function(player, amount)
				table.insert(calls, `{player.Name}:{amount}`)
			end,
			onReject = function(player, reason)
				table.insert(rejects, `{player.Name}:{reason}`)
			end,
		})
		local alice = { UserId = 1, Name = "alice" }
		onEvent(alice, 3)
		onEvent(alice, 99)
		onEvent(alice, 2)
		t.expect(#calls == 1 and calls[1] == "alice:3", "only the valid call ran")
		t.expect(rejects[1] == "alice:argument 1 is invalid")
		t.expect(rejects[2] == "alice:rate limited", "bad calls still spend budget")
	end)

	t.test("schema types accept good values and reject bad ones", function()
		local checks = Remote.schema({
			"string(1,4)",
			"integer(1,9)",
			"number(-1,1)",
			"boolean",
			"enum(red|blue)",
			"integer(0,3)?",
		})
		local function ok(...)
			return (Validate.args(checks, ...))
		end
		t.expect(ok("ab", 3, 0.5, true, "red", 2) and ok("abcd", 9, -1, false, "blue"))
		t.expect(not ok("", 3, 0.5, true, "red"), "too short")
		t.expect(not ok("abcde", 3, 0.5, true, "red"), "too long")
		t.expect(not ok("\255", 3, 0.5, true, "red"), "invalid utf8")
		t.expect(not ok(5, 3, 0.5, true, "red"), "wrong type")
		t.expect(not ok("ab", 3.5, 0.5, true, "red"), "fraction")
		t.expect(not ok("ab", 10, 0.5, true, "red"), "out of range")
		t.expect(not ok("ab", 3, 0 / 0, true, "red"), "NaN")
		t.expect(not ok("ab", 3, math.huge, true, "red"), "inf")
		t.expect(not ok("ab", 3, 0.5, "yes", "red"), "not a boolean")
		t.expect(not ok("ab", 3, 0.5, true, "green"), "not in the enum")
		t.expect(not ok("ab", 3, 0.5, true, "red", 4), "optional still range-checked")
		t.expect(not ok("ab", 3, 0.5, true, "red", 2, "x"), "extra argument")
		t.expect(not ok("ab", 3, 0.5, true), "missing required argument")
		local list = Validate.list(Validate.string(2), 2)
		t.expect(Remote.schema({ list })[1] == list, "a Check passes through")
	end)

	t.test("a malformed schema errors at load", function()
		for _, bad in
			{
				"string",
				"integer(5,1)",
				"number(a,b)",
				"enum()",
				"enum(a||b)",
				"float(0,1)",
				"boolean(1,2)",
			}
		do
			t.expect(not pcall(Remote.schema, { bad }), bad)
		end
	end)
end
