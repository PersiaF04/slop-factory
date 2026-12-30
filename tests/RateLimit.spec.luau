-- shared/RateLimit's per-player token bucket (#1756 server audit): a burst is bounded by
-- capacity, tokens refill at refillPerSec, keys stay isolated and `forget` frees one, and a
-- bucket drops into Remote.guard's limiter shape. The clock is injected so time is exact.
-- The wiring half is asserted on init.server's source: every remote()'s bucket is freed on
-- PlayerRemoving and both RemoteFunctions bucket by UserId with a bounded arg.
local fs = require("@lune/fs")
local RateLimit = require("../templates/simulator/src/shared/RateLimit")
local Remote = require("../packages/framework/src/Remote")

return function(t)
	t.test("a bucket allows a burst up to capacity, then refuses", function()
		local now = 0
		local limit = RateLimit.new(3, 1, function()
			return now
		end)
		t.expect(limit.take(1) and limit.take(1) and limit.take(1), "three in a burst")
		t.expect(not limit.take(1), "the fourth is refused")
	end)

	t.test("tokens refill at refillPerSec, capped at capacity", function()
		local now = 0
		local limit = RateLimit.new(2, 2, function()
			return now
		end)
		limit.take("p")
		limit.take("p")
		t.expect(not limit.take("p"), "empty")
		now = 0.5
		t.expect(limit.take("p"), "one token back after half a second")
		t.expect(not limit.take("p"), "not two")
		now = 10
		t.expect(limit.take("p") and limit.take("p"), "refill caps at capacity")
		t.expect(not limit.take("p"), "never above it")
	end)

	t.test("keys are isolated and forget frees one", function()
		local limit = RateLimit.new(1, 0, function()
			return 0
		end)
		t.expect(limit.take(111) and limit.take(222), "each key its own bucket")
		t.expect(not limit.take(111), "111 is spent")
		limit:forget(111)
		t.expect(limit.take(111), "a forgotten key starts full")
	end)

	t.test("a bucket slots into Remote.guard, which drops malformed calls", function()
		local ran, rejected = {}, {}
		local guard = Remote.guard({
			checks = Remote.schema({ "string(0,16)", "boolean" }), -- Equip's schema
			limiter = RateLimit.new(8, 1, function()
				return 0
			end),
			handler = function(_player, uid, equipped)
				table.insert(ran, `{uid}:{equipped}`)
			end,
			onReject = function(_player, reason)
				table.insert(rejected, reason)
			end,
		})
		local player = { UserId = 7 }
		guard(player, "abc", true) -- the one well-formed call
		guard(player, 5, true) -- uid of the wrong type
		guard(player, "abc", "yes") -- flag of the wrong type
		guard(player, string.rep("x", 17), true) -- an overlong uid
		guard(player, "abc") -- an argument short
		guard(player, "abc", true, "extra") -- one too many
		t.expect(#ran == 1 and ran[1] == "abc:true", "only the valid call ran")
		t.expect(#rejected == 5, "each malformed call was rejected")
	end)

	t.test("guards reject out-of-range numbers and unknown enums", function()
		local ran = 0
		local guard = Remote.guard({
			checks = Remote.schema({ "integer(1,10)", "enum(open|back)" }),
			limiter = RateLimit.new(8, 1, function()
				return 0
			end),
			handler = function()
				ran += 1
			end,
		})
		local player = { UserId = 7 }
		guard(player, 0, "open") -- below the range
		guard(player, 11, "open") -- above it
		guard(player, 1.5, "open") -- not an integer
		guard(player, 3, "sideways") -- off the enum
		guard(player, 3, "back") -- valid
		t.expect(ran == 1, "only the in-range, on-enum call ran")
	end)

	t.test("init.server forgets every remote bucket and bounds its RemoteFunctions", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			string.find(server, "limiter:forget(player.UserId)", 1, true) ~= nil,
			"PlayerRemoving frees each remote()'s bucket"
		)
		-- RedeemCode moved to CodeServer (#1756 server split), which init hands remoteLimiters.
		local codes = fs.readFile("templates/simulator/src/server/CodeServer.luau")
		t.expect(
			string.find(server, "limiters = remoteLimiters", 1, true) ~= nil
				and string.find(codes, "table.insert(ctx.limiters, codeLimit)", 1, true) ~= nil,
			"RedeemCode's bucket is forgotten with the rest"
		)
		t.expect(
			string.find(codes, "codeLimit:allow(player.UserId)", 1, true) ~= nil,
			"RedeemCode buckets by UserId, not the Player object"
		)
		t.expect(
			string.find(codes, 'type(input) ~= "string"', 1, true) ~= nil
				and string.find(codes, "#input > CodeDesk.MAX_LEN", 1, true) ~= nil,
			"RedeemCode bounds its unschema'd argument"
		)
		local reward = fs.readFile("templates/simulator/src/server/GroupReward.luau")
		t.expect(
			string.find(reward, "limiter:allow(player.UserId)", 1, true) ~= nil,
			"ClaimGroupReward buckets by UserId too"
		)
	end)
end
