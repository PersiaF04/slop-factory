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
end
